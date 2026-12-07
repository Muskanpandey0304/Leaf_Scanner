"""Download the new demo-plant datasets (mango, lemon, rose, hibiscus, money plant) from Mendeley Data.

Plan and dataset choices: docs/new_plants_plan.md ("lean set").

- Resumable: run it again after a stop and it carries on. Finished datasets are marked with a .done file.
- One dataset at a time, to fit in little disk space: download the zip (4 parallel connections),
  keep only original photos (paths containing "augment" are skipped), shrink every photo to <= 512 px,
  then delete the zip.
- Output: data/raw/new/<plant>/<dataset id>/<path inside the dataset>.jpg
- Log:    data/raw/new/download.log, and data/raw/new/summary.txt at the end (photo counts per folder).

Usage:
  python scripts/dl_new_plants.py          # download everything
  python scripts/dl_new_plants.py --plan   # only list what would be downloaded, with sizes
"""
import io
import json
import random
import re
import shutil
import sys
import threading
import time
import urllib.request
import zipfile
from collections import Counter
from concurrent.futures import ThreadPoolExecutor
from fnmatch import fnmatch
from pathlib import Path, PurePosixPath

from PIL import Image, ImageOps

ROOT = Path(__file__).resolve().parent.parent / "data" / "raw" / "new"
ZIPS = ROOT / "_zips"
LOG = ROOT / "download.log"
UA = {"User-Agent": "Mozilla/5.0"}
API = "https://data.mendeley.com/public-api/datasets"
MAX_SIDE = 512
IMG_EXT = {".jpg", ".jpeg", ".png", ".bmp", ".webp", ".tif", ".tiff"}
SKIP_WORDS = ("augment", "agument", "augument", "__macosx")  # datasets misspell "augmented"
PARTS = 4  # parallel connections per zip
MIN_FREE = 2e9  # keep at least 2 GB free on the disk

# (plant, Mendeley dataset id, mode, options). Small datasets first, so useful data arrives early.
# mode "zip":   download the zip files whose name contains one of options["zips"] (case-insensitive)
# mode "files": download single photos; options["folders"] = {folder name pattern: max photos or None}
DATASETS = [
    ("lemon", "3f83gxmv57", "zip", {"zips": ["Citrus"]}),
    ("lemon", "643f5bbc2t", "zip", {"zips": ["Root"]}),
    ("mango", "jpwtpv2c4s", "zip", {"zips": ["Raw Images"]}),
    ("mango", "6dvpywm2m2", "zip", {"zips": ["MLD24"]}),
    ("mango", "hxsnvwty3r", "files", {}),
    ("mango", "fn8dgf4hb5", "zip", {"zips": ["Original Mango"]}),
    ("mango", "rjr2jvhdfy", "zip", {"zips": ["Mango_Dataset", "Mango_V2"]}),
    ("mango", "3xd9n7jpc8", "zip", {"zips": ["multiple leaf"]}),
    ("rose", "8jtfk9szbg", "files", {}),
    ("hibiscus", "5bzy89brkv", "zip", {"zips": ["combined original"]}),
    ("lemon", "9ywvpv3xtg", "zip", {"zips": ["LLD"]}),
    ("rose", "8chrjdxn79", "zip", {"zips": ["Processed Image"]}),
    ("hibiscus", "wwpxmwdd7v", "files", {}),
    ("mango", "7ghdbftp54", "zip", {"zips": ["Mango Dataset"]}),
    ("rose", "mdtpp2cmj4", "zip", {"zips": ["Rose Leaf DataSet"]}),
    ("money_plant", "kd8hs7ch6t", "files", {"folders": {"Healthy": 900, "Un-Healthy": 900, "Yellow Leaf": None}}),
    ("hibiscus", "5g238dv4ht", "zip", {"zips": ["Data for Leaf Disease"]}),
]

_log_lock = threading.Lock()


def log(msg):
    line = time.strftime("%H:%M:%S ") + msg
    with _log_lock:
        print(line, flush=True)
        ROOT.mkdir(parents=True, exist_ok=True)
        with open(LOG, "a", encoding="utf-8") as f:
            f.write(line + "\n")


def get_json(url):
    for attempt in range(8):
        try:
            with urllib.request.urlopen(urllib.request.Request(url, headers=UA), timeout=180) as r:
                return json.loads(r.read())
        except Exception as e:  # noqa: BLE001
            log(f"  api retry {attempt + 1}: {e}")
            time.sleep(10 * (attempt + 1))
    raise RuntimeError("API not reachable: " + url)


def get_bytes(url, tries=6):
    err = None
    for attempt in range(tries):
        try:
            with urllib.request.urlopen(urllib.request.Request(url, headers=UA), timeout=180) as r:
                return r.read()
        except Exception as e:  # noqa: BLE001
            err = e
            time.sleep(5 * (attempt + 1))
    raise RuntimeError(err)


def safe_rel(name):
    """Turn a path from inside a zip into a safe relative path (no '..', no drive letters)."""
    parts = []
    for p in PurePosixPath(name.replace("\\", "/")).parts:
        if p in ("", ".", "..", "/") or ":" in p:
            continue
        parts.append(re.sub(r'[<>"|?*\x00-\x1f]', "_", p).strip() or "_")
    return Path(*parts) if parts else None


def save_photo(fileobj, dest):
    """Decode a photo, fix its rotation, shrink it to <= MAX_SIDE and save as JPEG. Returns True if saved."""
    dest = dest.with_suffix(".jpg")
    if dest.exists():
        return True
    try:
        im = Image.open(fileobj)
        im.draft("RGB", (MAX_SIDE * 2, MAX_SIDE * 2))  # fast JPEG decode at reduced size
        im = ImageOps.exif_transpose(im).convert("RGB")
        im.thumbnail((MAX_SIDE, MAX_SIDE))
        dest.parent.mkdir(parents=True, exist_ok=True)
        tmp = dest.with_suffix(".tmp")
        im.save(tmp, "JPEG", quality=90)
        tmp.replace(dest)
        return True
    except Exception:  # noqa: BLE001  (broken or non-photo file)
        return False


def skip(name):
    low = name.lower().replace("\\", "/")
    for keep in ("without augment", "non-augment", "non augment", "no augment"):
        low = low.replace(keep, "")
    return any(w in low for w in SKIP_WORDS) or "/._" in "/" + low


# ---------- zip download (parallel ranges, resumable) ----------

def download(url, dest, size):
    prog_file = dest.with_name(dest.name + ".prog.json")
    if dest.exists() and dest.stat().st_size == size and not prog_file.exists():
        return
    free = shutil.disk_usage(dest.parent).free
    if not dest.exists() and free - size < MIN_FREE:
        raise RuntimeError(f"not enough disk space: need {size / 1e9:.1f} GB, free {free / 1e9:.1f} GB")
    lock = threading.Lock()
    step = -(-size // PARTS)
    bounds = [(i * step, min(size, (i + 1) * step) - 1) for i in range(PARTS)]
    done = json.loads(prog_file.read_text()) if prog_file.exists() else {str(i): 0 for i in range(PARTS)}
    if not prog_file.exists() or not dest.exists() or dest.stat().st_size != size:
        prog_file.write_text(json.dumps(done))
        with open(dest, "wb") as f:
            f.truncate(size)
        done = {str(i): 0 for i in range(PARTS)}
        prog_file.write_text(json.dumps(done))

    def part(i):
        start, end = bounds[i]
        need = end - start + 1
        for attempt in range(40):
            have = done[str(i)]
            if have >= need:
                return
            req = urllib.request.Request(url, headers={**UA, "Range": f"bytes={start + have}-{end}"})
            try:
                with urllib.request.urlopen(req, timeout=180) as r:
                    if r.status != 206:
                        raise RuntimeError(f"server ignored range request (HTTP {r.status})")
                    with open(dest, "r+b") as f:
                        f.seek(start + have)
                        while True:
                            chunk = r.read(1 << 20)
                            if not chunk:
                                break
                            f.write(chunk)
                            with lock:
                                done[str(i)] += len(chunk)
                                prog_file.write_text(json.dumps(done))
            except Exception as e:  # noqa: BLE001
                log(f"    part {i} retry {attempt + 1}: {e}")
                time.sleep(min(120, 10 * (attempt + 1)))
        raise RuntimeError(f"part {i} failed")

    stop = threading.Event()

    def progress():
        t0, b0 = time.time(), sum(done.values())
        while not stop.wait(120):
            b = sum(done.values())
            speed = (b - b0) / max(1, time.time() - t0)
            eta = (size - b) / speed / 60 if speed > 0 else float("inf")
            log(f"    {b / 1e6:,.0f} / {size / 1e6:,.0f} MB  {speed / 1e6:.2f} MB/s  ~{eta:.0f} min left")

    threading.Thread(target=progress, daemon=True).start()
    try:
        with ThreadPoolExecutor(PARTS) as ex:
            list(ex.map(part, range(PARTS)))
    finally:
        stop.set()
    prog_file.unlink()


def extract(src, out_dir, depth=0):
    """Save every original photo from a zip (and zips inside it) into out_dir. Returns (saved, failed)."""
    saved = failed = 0
    with zipfile.ZipFile(src) as z:
        for m in z.infolist():
            if m.is_dir() or skip(m.filename):
                continue
            rel = safe_rel(m.filename)
            if rel is None:
                continue
            ext = rel.suffix.lower()
            if ext == ".zip" and depth < 2:
                tmp = ZIPS / f"_inner_{depth}.zip"
                with z.open(m) as fi, open(tmp, "wb") as fo:
                    shutil.copyfileobj(fi, fo, 1 << 20)
                s, f = extract(tmp, out_dir / rel.with_suffix(""), depth + 1)
                tmp.unlink()
                saved, failed = saved + s, failed + f
            elif ext in IMG_EXT:
                dest = out_dir / rel
                with z.open(m) as fi:
                    ok = save_photo(io.BytesIO(fi.read()), dest)
                saved, failed = saved + ok, failed + (not ok)
                if (saved + failed) % 2000 == 0:
                    log(f"    extracted {saved:,} photos")
    return saved, failed


def run_zip(meta, out_dir, opts, plan_only):
    files = [f for f in meta["files"] if any(k.lower() in f["filename"].lower() for k in opts["zips"])]
    if not files:
        raise RuntimeError("no zip matched " + str(opts["zips"]) + " in " + str([f["filename"] for f in meta["files"]]))
    for f in files:
        size = f["content_details"]["size"]
        log(f"  {f['filename']}  {size / 1e6:,.0f} MB")
        if plan_only:
            continue
        ZIPS.mkdir(parents=True, exist_ok=True)
        zpath = ZIPS / f"{meta['id']}__{re.sub(r'[^A-Za-z0-9._-]', '_', f['filename'])}"
        download(f["content_details"]["download_url"], zpath, size)
        log("  downloaded, extracting")
        saved, failed = extract(zpath, out_dir / safe_rel(Path(f["filename"]).stem))
        log(f"  saved {saved:,} photos ({failed} unreadable files skipped)")
        if saved == 0:
            with zipfile.ZipFile(zpath) as z:
                names = [m.filename for m in z.infolist()]
            log(f"  zip kept for checking; {len(names)} entries, first ones: {names[:25]}")
            raise RuntimeError("no photos found in " + f["filename"])
        zpath.unlink()


def run_files(meta, out_dir, opts, plan_only):
    folders = {f["id"]: f for f in get_json(f"{API}/{meta['id']}/folders/{meta['version']}")}

    def path_of(fid):
        names = []
        while fid in folders:
            names.append(folders[fid]["name"])
            fid = folders[fid].get("parent_id")
        return "/".join(reversed(names))

    by_folder = {}
    for f in meta["files"]:
        by_folder.setdefault(f.get("folder_id"), []).append(f)
    rng = random.Random(0)
    jobs = []
    for fid, fs in sorted(by_folder.items(), key=lambda kv: path_of(kv[0])):
        p = path_of(fid)
        name = p.rsplit("/", 1)[-1]
        rules = opts.get("folders")
        if skip(p):
            chosen = []
        elif rules is None:
            chosen = fs
        else:
            limit = next((v for k, v in rules.items() if fnmatch(name.lower(), k.lower())), "skip")
            chosen = [] if limit == "skip" else (fs if limit is None or limit >= len(fs) else rng.sample(fs, limit))
        mb = sum(f["size"] for f in chosen) / 1e6
        log(f"  folder '{p or '(root)'}': {len(fs)} files, taking {len(chosen)} ({mb:,.0f} MB)")
        for f in chosen:
            dest = out_dir / (safe_rel(p) or Path(".")) / safe_rel(f["filename"])
            jobs.append((f["content_details"]["download_url"], dest))
    if plan_only:
        return
    counts = Counter()

    def one(job):
        url, dest = job
        if dest.with_suffix(".jpg").exists():
            return True
        try:
            return save_photo(io.BytesIO(get_bytes(url)), dest)
        except Exception:  # noqa: BLE001
            return False

    with ThreadPoolExecutor(8) as ex:
        for i, ok in enumerate(ex.map(one, jobs), 1):
            counts[ok] += 1
            if i % 500 == 0:
                log(f"    {i:,} / {len(jobs):,} photos")
    log(f"  saved {counts[True]:,} photos ({counts[False]} failed)")
    if counts[False] > 0.02 * len(jobs):
        raise RuntimeError("too many failed photos, will retry on the next run")


def summary():
    lines = []
    for ds in sorted(p for p in ROOT.glob("*/*") if p.is_dir() and p.parent.name != "_zips"):
        c = Counter()
        for img in ds.rglob("*.jpg"):
            rel = img.relative_to(ds).parts[:-1]
            c["/".join(rel[-2:]) or "(root)"] += 1
        lines.append(f"== {ds.parent.name}/{ds.name}: {sum(c.values()):,} photos")
        lines += [f"   {n:6,}  {k}" for k, n in sorted(c.items())]
    (ROOT / "summary.txt").write_text("\n".join(lines) + "\n", encoding="utf-8")


def main():
    plan_only = "--plan" in sys.argv
    log("==== start" + (" (plan only)" if plan_only else ""))
    failed = []
    for plant, did, mode, opts in DATASETS:
        out_dir = ROOT / plant / did
        if (out_dir / ".done").exists():
            log(f"{plant}/{did}: already done")
            continue
        try:
            meta = get_json(f"{API}/{did}")
            log(f"{plant}/{did} v{meta['version']}: {meta['name'][:70]}")
            (run_zip if mode == "zip" else run_files)(meta, out_dir, opts, plan_only)
            if not plan_only:
                out_dir.mkdir(parents=True, exist_ok=True)
                (out_dir / ".done").write_text(time.strftime("%Y-%m-%d %H:%M"))
        except Exception as e:  # noqa: BLE001
            log(f"  FAILED {plant}/{did}: {e}")
            failed.append(did)
    if not plan_only:
        summary()
    log(f"==== finished; failed: {failed or 'none'}")


if __name__ == "__main__":
    main()
