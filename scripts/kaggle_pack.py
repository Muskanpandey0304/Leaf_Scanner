"""Pack data/processed4 for Kaggle: ONE zip with only what train.py reads (images in the manifest, masks, csv/json),
plus the ImageNet EfficientNet-B0 weights from the local torch cache (so Kaggle needs no internet).

  .venv\\Scripts\\python.exe scripts\\kaggle_pack.py            -> data/kaggle/leafscanner-data.zip
  options: --max_pv 20000   keep only this many PlantVillage training photos (smaller upload; PlantVillage is 60% of the
                             data but only ~10-20% of each training epoch, so the loss in accuracy should be small)
Then follow docs/kaggle_training.md.
"""
import argparse
import random
import zipfile
from pathlib import Path

import pandas as pd

ROOT = Path(__file__).resolve().parent.parent
D = ROOT / "data" / "processed4"
OUT = ROOT / "data" / "kaggle"

ap = argparse.ArgumentParser()
ap.add_argument("--max_pv", type=int, default=0)
a = ap.parse_args()

df = pd.read_csv(D / "manifest.csv")
if a.max_pv:
    pv = df[(df.source == "plantvillage") & (df.split == "train")]
    drop = set(pv.path.sample(max(0, len(pv) - a.max_pv), random_state=0))
    df = df[~df.path.isin(drop)]
    print("PlantVillage train photos kept:", a.max_pv)
OUT.mkdir(parents=True, exist_ok=True)
zpath = OUT / "leafscanner-data.zip"
mm = pd.read_csv(D / "masks_meta.csv")
with zipfile.ZipFile(zpath, "w", zipfile.ZIP_STORED) as z:  # JPEGs do not compress further
    df.to_csv(OUT / "manifest.csv", index=False)
    z.write(OUT / "manifest.csv", "manifest.csv")
    for f in ("masks_meta.csv", "tiers.json", "new_classes.json"):
        z.write(D / f, f)
    for i, p in enumerate(df.path):
        z.write(D / "images" / p, f"images/{p}")
    keep = set(df.path)
    for m in mm.itertuples():
        if m.path in keep:
            z.write(D / "masks" / m.mask, f"masks/{m.mask}")
print("photos", len(df), "->", zpath, round(zpath.stat().st_size / 1e9, 2), "GB")
code = OUT / "code"  # second, tiny Kaggle dataset: the training script + ImageNet weights
code.mkdir(exist_ok=True)
(code / "train.py").write_bytes((ROOT / "scripts" / "train.py").read_bytes())
w = list((Path.home() / ".cache" / "torch" / "hub" / "checkpoints").glob("efficientnet_b0_*.pth"))
if w:
    (code / w[0].name).write_bytes(w[0].read_bytes())
    print("code folder:", code, "->", [f.name for f in code.iterdir()])
else:
    print("ImageNet weights not in the local cache: turn Internet ON in the Kaggle notebook and drop --init_weights")
