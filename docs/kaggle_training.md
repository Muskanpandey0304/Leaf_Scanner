# Training Leaf Scanner on Kaggle (free GPU)

Why: the GTX 1650 needs about 10 minutes per 40,000-photo epoch (measured in `scripts/train_run4.log`), so a full run takes
about 5 hours. A Kaggle P100 / T4 should be several times faster: estimated 1 to 1.5 hours (not measured yet; the first epoch
tells the truth).

## One-time setup
1. Kaggle account + verify the phone number (needed for GPU).
2. Make the upload files: `.venv\Scripts\python.exe scripts\kaggle_pack.py`
   - `data/kaggle/leafscanner-data.zip` (about 2.3 GB: photos, leaf masks, manifest)
   - `data/kaggle/code/` (train.py + the ImageNet EfficientNet-B0 weights, about 21 MB)
   - smaller upload: add `--max_pv 20000` (keeps 20,000 of the 54,305 PlantVillage photos; saves ~0.8 GB)
3. kaggle.com -> Datasets -> New Dataset:
   - upload `leafscanner-data.zip`, title **leafscanner-data**, keep it private
   - upload the files inside `data/kaggle/code/`, title **leafscanner-code**, private
   Kaggle may unpack the zip automatically (you then see `images/`, `masks/`, `manifest.csv`). If it stays a zip, use the
   unzip line in the notebook below.

## Each training run
1. kaggle.com -> Code -> New Notebook. Settings (right side): Accelerator = **GPU P100** (or T4 x1), Internet off is fine.
   "Add data": add both datasets.
2. Smoke test first (1-2 minutes), to check the paths:
```
# only if the data is still a zip:
# !mkdir -p /kaggle/working/data && unzip -q /kaggle/input/leafscanner-data/leafscanner-data.zip -d /kaggle/working/data
DATA = "/kaggle/input/leafscanner-data"      # or "/kaggle/working/data" after unzipping
!python /kaggle/input/leafscanner-code/train.py --data {DATA} --out /kaggle/working/smoke \
    --init_weights /kaggle/input/leafscanner-code/efficientnet_b0_rwightman-7f5810bc.pth --epochs 1 --samples 960 --workers 4
```
3. Real run (write down the epoch time):
```
!python /kaggle/input/leafscanner-code/train.py --data {DATA} --out /kaggle/working/models_run5 \
    --init_weights /kaggle/input/leafscanner-code/efficientnet_b0_rwightman-7f5810bc.pth \
    --epochs 20 --samples 50000 --field_weight 8 --balance 0.5 --bg_p 0.5 --workers 4
```
   Optional second run with `--bg_p 0` and `--out /kaggle/working/models_run5_nobg` to see whether the background swap helps
   (compare `test_plantdoc` accuracy in report.json).
4. Click "Save Version" -> "Save & Run All" so it keeps running even if you close the tab (commit mode), or keep the tab open.
5. When done: Output tab -> download `models_run5/` (best.pt, classes.json, report.json) into `d:\disease_detection\models_run5\`.
6. Locally: `assign_tiers.py models_run5 data/processed4`, `export_onnx.py`, knowledge base, APK.

## Notes
- Kaggle limits (about 30 GPU hours per week, 12 hours per session) and dataset size limits change: check the current numbers.
- If the notebook cannot find a file, run `!ls /kaggle/input/leafscanner-data | head` and fix DATA.
