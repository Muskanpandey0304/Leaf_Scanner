"""Dataset v4 for run 5: processed3 + the new demo plants (mango, rose, citrus/lemon, hibiscus, money plant).

Reads the photos downloaded by scripts/dl_new_plants.py (data/raw/new/<plant>/<dataset id>/...), and writes
data/processed4/{images, masks, manifest.csv, masks_meta.csv, tiers.json, new_classes.json, clean_report.txt}.

Cleaning steps for the NEW photos (existing images are hard-linked from processed3, unchanged):
  1. labels from folder names (scripts/label_map4.py); excluded folders (fruit, deficiency, tea ...) are dropped
  2. EXIF-fixed, <= 256 px, unreadable / blank / very blurry photos dropped
  3. leaf segmentation (scripts/leafmask.py): a mask PNG per photo, used for background-swap augmentation in train.py
  4. near-duplicates removed: 256-bit hash of the leaf's bounding box (also mirrored) AND a 24x24 pixel check must agree
     (a 64-bit hash alone matched different leaves of similar shape: checked by eye on mango pairs)
  5. same-leaf groups kept together: photos taken seconds apart / in a numbered run share one split
  6. a photo that matches a photo with a DIFFERENT label is a label conflict: both are dropped
  7. per-class cap so a few huge classes do not swamp training; split by cluster 70 / 15 / 15 (train / val / test_new)
  'test_new' is lab-style data (leaf on plain background): it measures the new classes but is NOT field accuracy.

Run:  .venv\\Scripts\\python.exe scripts\\build_dataset4.py
"""
import csv
import json
import os
import pickle
import random
import re
import shutil
import sys
from collections import Counter, defaultdict
from multiprocessing import Pool
from pathlib import Path

import cv2
import numpy as np
import pandas as pd
from PIL import Image

sys.path.insert(0, str(Path(__file__).resolve().parent))
from label_map4 import GENERIC, TABLES, label_for  # noqa: E402
from leafmask import leaf_mask  # noqa: E402

ROOT = Path(__file__).resolve().parent.parent / "data"
OLD = ROOT / "processed3"
OUT = ROOT / "processed4"
RAW = ROOT / "raw" / "new"
MAXSIDE = 256
HASH_T = 20           # candidate duplicate: <= 20 of 256 hash bits differ ...
MAD_T = 10.0          # ... and the mean grey difference of the 24x24 thumbnails over the leaf pixels is below this
POP16 = np.array([bin(i).count("1") for i in range(65536)], dtype=np.uint8)
MIN_BLUR = 6.0        # variance of the Laplacian inside the leaf: below = out of focus
MIN_STD = 6.0         # grey-level spread of the whole photo: below = blank / uniform
CAP, CAP_HEALTHY, CAP_GENERIC = 2500, 3500, 400
MIN_SOURCE = 30       # a source counts for a class only with this many photos left after cleaning
SPLIT = (0.70, 0.15)  # train, val; the rest = test_new
random.seed(0)


def gather():
    items = []
    for plant_dir in sorted(p for p in RAW.iterdir() if p.is_dir() and not p.name.startswith("_")):
        for ds in sorted(p for p in plant_dir.iterdir() if p.is_dir()):
            if ds.name not in TABLES:  # e.g. 5g238dv4ht: hibiscus photos without disease labels, background removed
                continue
            for f in ds.rglob("*.jpg"):
                rel = f.relative_to(ds)
                lab = label_for(ds.name, list(rel.parts[:-1]))
                if lab:
                    items.append({"path": str(f), "label": lab, "source": ds.name, "stem": f.stem})
    return items


def dhash256(gray):
    g = cv2.resize(gray, (17, 16), interpolation=cv2.INTER_AREA).astype(np.int16)
    return np.packbits((g[:, 1:] > g[:, :-1]).flatten()).view(np.uint64)  # 4 words


def process(args):
    idx, path = args
    try:
        im = Image.open(path).convert("RGB")
        im.thumbnail((MAXSIDE, MAXSIDE), Image.BILINEAR)
        bgr = np.ascontiguousarray(np.asarray(im)[..., ::-1])
        gray = cv2.cvtColor(bgr, cv2.COLOR_BGR2GRAY)
        mask, info = leaf_mask(bgr)
        spread = float(gray.std())
        lap = cv2.Laplacian(gray, cv2.CV_64F)
        blur = float(lap[mask > 0].var()) if mask.sum() > 50 else float(lap.var())
        ys, xs = np.nonzero(mask)
        pad = int(0.03 * MAXSIDE)
        y0, y1 = max(0, ys.min() - pad), min(gray.shape[0], ys.max() + 1 + pad)
        x0, x1 = max(0, xs.min() - pad), min(gray.shape[1], xs.max() + 1 + pad)
        crop = gray[y0:y1, x0:x1]
        h, hf = dhash256(crop), dhash256(np.ascontiguousarray(crop[:, ::-1]))
        thumb = cv2.resize(crop, (24, 24), interpolation=cv2.INTER_AREA)
        name = f"new_{idx}.jpg"
        (OUT / "images").mkdir(parents=True, exist_ok=True)
        (OUT / "masks").mkdir(parents=True, exist_ok=True)
        im.save(OUT / "images" / name, quality=92)
        cv2.imwrite(str(OUT / "masks" / f"new_{idx}.png"), mask * 255)
        return idx, name, info["kind"], info["frac"], blur, spread, h, hf, thumb
    except Exception as e:  # noqa: BLE001
        return idx, None, str(e), 0, 0, 0, None, None, None


def bitdist(a, b):
    """Hamming distance between (n,4) uint64 hashes a and one hash b (4,) -> (n,)"""
    x = np.ascontiguousarray(a ^ b).view(np.uint16)
    return POP16[x].sum(axis=1, dtype=np.int32)


def fgmasks(T):
    """(n,24,24) thumbnails -> boolean 'not background' masks (background = median grey of the thumbnail border)."""
    ring = np.concatenate([T[:, 0, :], T[:, -1, :], T[:, :, 0], T[:, :, -1]], axis=1)
    bg = np.median(ring, axis=1)
    return np.abs(T.astype(np.int16) - bg[:, None, None]) > 25


def _same_pixels(ta, fa, tb, fb):
    """Mean grey difference over the leaf pixels of either photo (so a black or white background cannot hide that two
    leaves differ). Falls back to the whole thumbnail when there are almost no leaf pixels."""
    u = fa | fb
    d = np.abs(tb.astype(np.int16) - ta)
    return (d[u].mean() if u.sum() >= 12 else d.mean()) < MAD_T


def is_dup(H, HF, T, F, a, b):
    """True if photo b equals photo a, or its mirror image (hash close AND leaf pixels close)."""
    if bitdist(H[b:b + 1], H[a])[0] <= HASH_T and _same_pixels(T[a], F[a], T[b], F[b]):
        return True
    return bitdist(HF[b:b + 1], H[a])[0] <= HASH_T and _same_pixels(T[a], F[a], T[b][:, ::-1], F[b][:, ::-1])


class DSU:
    def __init__(self, n):
        self.p = list(range(n))

    def find(self, x):
        while self.p[x] != x:
            self.p[x] = self.p[self.p[x]]
            x = self.p[x]
        return x

    def union(self, a, b):
        self.p[self.find(a)] = self.find(b)


def time_key(stem):
    m = re.search(r"(\d{4})(\d{2})(\d{2})[_-](\d{2})(\d{2})(\d{2})", stem)
    if not m:
        return None
    y, mo, d, h, mi, s = map(int, m.groups())
    return (((y * 12 + mo) * 31 + d) * 24 + h) * 3600 + mi * 60 + s


def main():
    if not RAW.exists():
        sys.exit("run scripts/dl_new_plants.py first")
    OUT.mkdir(parents=True, exist_ok=True)
    rep = []

    def say(*a):
        s = " ".join(str(x) for x in a)
        print(s, flush=True)
        rep.append(s)

    items = gather()
    say("new photos with a label:", len(items), "| classes:", len({i["label"] for i in items}))

    # 1-3. process
    cache = OUT / "_res.pkl"
    if os.environ.get("REUSE") and cache.exists():  # only the duplicate / split logic changed: skip the slow step
        res = pickle.load(open(cache, "rb"))
        say("re-using processed photos from", cache.name)
    else:
        with Pool(max(1, (os.cpu_count() or 4) - 2)) as pool:
            res = pool.map(process, [(i, it["path"]) for i, it in enumerate(items)], chunksize=64)
        pickle.dump(res, open(cache, "wb"))
    ok = {}
    bad = Counter()
    for idx, name, kind, frac, blur, spread, h, hf, thumb in res:
        if name is None:
            bad["unreadable"] += 1
            continue
        if spread < MIN_STD:
            bad["blank (uniform photo)"] += 1
            continue
        if blur < MIN_BLUR:
            bad["very blurry"] += 1
            continue
        ok[idx] = dict(items[idx], name=name, kind=kind, frac=frac, blur=blur, h=h, hf=hf, thumb=thumb)
    say("dropped while processing:", dict(bad), "| kept", len(ok))
    say("leaf masks:", dict(Counter(v["kind"] for v in ok.values())))

    # 4-6. duplicates, same-leaf groups, label conflicts - per crop (a crop never duplicates another crop)
    crop_of = lambda lab: lab.split("__")[0] if lab != GENERIC else "hibiscus"
    by_crop = defaultdict(list)
    for i, v in ok.items():
        by_crop[crop_of(v["label"])].append(i)
    drop, conflict = set(), set()
    clusters = []
    for crop, ids in sorted(by_crop.items()):
        ids = sorted(ids)
        H = np.stack([ok[i]["h"] for i in ids]).astype(np.uint64)  # (n, 4)
        HF = np.stack([ok[i]["hf"] for i in ids]).astype(np.uint64)
        T = np.stack([ok[i]["thumb"] for i in ids])  # (n, 24, 24)
        F = fgmasks(T)
        n = len(ids)
        dsu = DSU(n)
        dup_edges = []
        for a in range(n - 1):
            d = np.minimum(bitdist(H[a + 1:], H[a]), bitdist(HF[a + 1:], H[a]))
            for b in np.nonzero(d <= HASH_T)[0]:
                b = a + 1 + int(b)
                if is_dup(H, HF, T, F, a, b):
                    dsu.union(a, b)
                    dup_edges.append((a, b))
        for a, b in dup_edges:
            if ok[ids[a]]["label"] != ok[ids[b]]["label"]:
                conflict.update((ids[a], ids[b]))
        # same-leaf groups: photos in the same 30-second window (time-stamped names) or in a run of 6 numbered photos.
        # Fixed windows, not chains, so one long photo session does not become a single giant group.
        buckets = {}
        for a in range(n):
            v = ok[ids[a]]
            t = time_key(v["stem"])
            m = re.fullmatch(r"\((\d+)\)", v["stem"])
            if t is not None:
                key = (v["source"], "t", t // 30)
            elif m:
                key = (v["source"], v["label"], int(m.group(1)) // 6)
            else:
                continue
            if key in buckets:
                dsu.union(a, buckets[key])
            else:
                buckets[key] = a
        comp = defaultdict(list)
        for a in range(n):
            comp[dsu.find(a)].append(a)
        for members in comp.values():
            kept = []
            for a in members:
                if ids[a] in conflict:
                    continue
                dup = any(is_dup(H, HF, T, F, k, a) for k in kept)
                if dup:
                    drop.add(ids[a])
                else:
                    kept.append(a)
            if kept:
                clusters.append([ids[a] for a in kept])
    say("near-duplicates removed:", len(drop), "| label conflicts removed:", len(conflict))
    pre = Counter(ok[i]["source"] for c in clusters for i in c)

    # 7. cap per class, split by cluster
    random.shuffle(clusters)
    count = Counter()
    rows_new, kept_by_class_source = [], defaultdict(Counter)
    for members in clusters:
        lab = ok[members[0]]["label"]
        cap = CAP_GENERIC if lab == GENERIC else (CAP_HEALTHY if lab.endswith("__healthy") else CAP)
        r = random.random()
        split = "train" if r < SPLIT[0] else ("val" if r < SPLIT[0] + SPLIT[1] else "test_new")
        for i in members:
            if count[lab] >= cap:
                break
            count[lab] += 1
            rows_new.append([ok[i]["name"], lab, "new_" + ok[i]["source"], split, i])
            kept_by_class_source[lab][ok[i]["source"]] += 1
    say("photos after cleaning and caps:", len(rows_new), "| photos per source before caps:", dict(pre))

    # photos that were dropped (duplicates, conflicts, over cap) stay on disk but are not in the manifest;
    # scripts/kaggle_pack.py only packs what the manifest lists

    # existing images: hard-link from processed3
    old = pd.read_csv(OLD / "manifest.csv")
    for p in old.path:
        dst = OUT / "images" / p
        if not dst.exists():
            try:
                os.link(OLD / "images" / p, dst)
            except OSError:
                shutil.copy2(OLD / "images" / p, dst)
    say("existing images linked:", len(old))

    allrows = [list(x) for x in old[["path", "label", "source", "split"]].itertuples(index=False)]
    allrows += [r[:4] for r in rows_new]
    with open(OUT / "manifest.csv", "w", newline="") as f:
        w = csv.writer(f)
        w.writerow(["path", "label", "source", "split"])
        w.writerows(allrows)
    with open(OUT / "masks_meta.csv", "w", newline="") as f:
        w = csv.writer(f)
        w.writerow(["path", "mask", "kind", "frac"])
        for name, lab, src, split, i in rows_new:
            w.writerow([name, name.replace(".jpg", ".png"), ok[i]["kind"], round(ok[i]["frac"], 3)])

    # tiers: old classes keep theirs; a NEW class is A only when >= 3 independent sources still have photos for it
    tiers = json.load(open(OLD / "tiers.json"))
    new_classes = sorted({r[1] for r in rows_new} - set(tiers) - {GENERIC})
    for c in new_classes:
        n_src = sum(1 for s, k in kept_by_class_source[c].items() if k >= MIN_SOURCE)
        tiers[c] = "A" if n_src >= 3 else "B"
    json.dump(tiers, open(OUT / "tiers.json", "w"), indent=1)
    json.dump({"new_classes": new_classes}, open(OUT / "new_classes.json", "w"), indent=1)

    tbl = defaultdict(Counter)
    for _, lab, _, sp, _ in rows_new:
        tbl[lab][sp] += 1
    say(f"\n{'new class':36s} tier  train   val  test  sources")
    for lab in sorted(tbl):
        c = tbl[lab]
        srcs = sum(1 for k in kept_by_class_source[lab].values() if k >= MIN_SOURCE)
        say(f"{lab:36s} {tiers.get(lab, '-'):>4s} {c['train']:6d} {c['val']:5d} {c['test_new']:5d}  {srcs}")
    say("\ntotal rows", len(allrows), "| classes", len({r[1] for r in allrows}))
    (OUT / "clean_report.txt").write_text("\n".join(rep) + "\n", encoding="utf-8")


if __name__ == "__main__":
    main()
