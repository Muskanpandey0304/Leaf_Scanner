# New plants plan (for the judges' demo)

Chosen 2026-12-06. Goal: common plants found around Palghar that can be scanned live in a demo.
Every plant must have a **healthy** class from at least two sources, so healthy leaves are not tagged as diseased.

Licenses are NOT checked yet: open each Mendeley page and read the "Licence" field before downloading.
Image counts are original photos (augmented copies are not counted and should not be used for training or testing).

## 1. Mango

| Dataset | Link | Photos | Classes |
|---|---|---|---|
| MangoLeafBD (main) | https://data.mendeley.com/datasets/hxsnvwty3r/1 | 4,000 (500 per class) | anthracnose, bacterial canker, cutting weevil, die back, gall midge, powdery mildew, sooty mould, **healthy** |
| MLD24 (Daffodil Univ.) | https://data.mendeley.com/datasets/6dvpywm2m2 | 6,400 (800 per class) | same 8 classes as MangoLeafBD |
| Mango Leaf Disease Dataset (2024) | https://data.mendeley.com/datasets/7ghdbftp54 | 2,336 | same 8 classes |
| MLD-BD | https://data.mendeley.com/datasets/rjr2jvhdfy | 3,000 (600 per class) | anthracnose, bacterial canker, die back, gall midge, **healthy** |
| Mango Dataset (fn8dgf4hb5) | https://data.mendeley.com/datasets/fn8dgf4hb5 | 1,319 | anthracnose, die back, gall midge, powdery mildew, **healthy** |
| Mango, Lychee & Jackfruit (Chittagong Hill Tracts), v3 | https://data.mendeley.com/datasets/94srbmydkw/3 | 7,609 mango | **11 mango classes** incl. **red rust (algal leaf spot)** 249; full list to check on the page |
| Multi-crop leaf set (mango part) | https://data.mendeley.com/datasets/3xd9n7jpc8 | 7,255 for 4 crops | 21 classes over cashew, jackfruit, mango, tomato (check mango classes) |
| MLDID (optional) | https://data.mendeley.com/datasets/jpwtpv2c4s/1 | 3,000 | 5 classes (check list) |

About 25,000 original mango photos. The 8 core classes each come from 3-5 independent sources, which meets the tier A rule.
Possible extra classes from the Chittagong set: red rust, plus whatever else its 11 classes hold (check).
All sources are from Bangladesh: run a perceptual-hash duplicate check across them before splitting (some photos may be shared).
Paper: https://www.ncbi.nlm.nih.gov/pmc/articles/PMC9932726/

## 2. Hibiscus

| Dataset | Link | Photos | Classes |
|---|---|---|---|
| Hibiscus + Tea, v4 (main) | https://data.mendeley.com/datasets/5bzy89brkv | 1,165 hibiscus | **healthy**, mild edge damage, citrus spot, slightly diseased, early mild spotting, wrinkled, senescent, fungal infected |
| Rose / Hibiscus / Marigold | https://data.mendeley.com/datasets/2vzp6ss7vg | 567 hibiscus | healthy, diseased |
| Hibiscus healthy vs diseased | https://data.mendeley.com/datasets/wwpxmwdd7v | 480 | **healthy 240**, diseased 240 |
| 7-species medicinal set (hibiscus part) | https://data.mendeley.com/datasets/23tnz64w5m | ? | several leaf conditions incl. **healthy** |
| Plant Leaf Disease Recognition (hibiscus part) | https://data.mendeley.com/datasets/5g238dv4ht | 1,328 hibiscus | bacterial, fungal, viral (exact classes to check after download) |
| Leaf disease, mobile camera (IEEE DataPort) | https://ieee-dataport.org/documents/leaf-disease-augmentation-real-world-mobile-camera-denoising-dataset | ? | hibiscus, guava, mint, papaya; 20 classes, may include powdery mildew and rust (check; needs IEEE login) |

**No public dataset names specific hibiscus diseases** (rust, powdery mildew, mealybug, leaf spot): labels are healthy/diseased or vague.
Plan: download all, look at the photos, and relabel into **healthy / leaf spot (fungal) / other damage**; drop "senescent" and "wrinkled" or map them.
Decision 2026-12-06: no photos of our own. Hibiscus stays at what public data gives (healthy / leaf spot / other damage, or better if the unchecked sets name more diseases).
Paper: https://www.ncbi.nlm.nih.gov/pmc/articles/PMC12828367/

## 3. Rose

| Dataset | Link | Photos | Classes |
|---|---|---|---|
| Multifaceted Rose Leaf Disease, **v3** (main) | https://data.mendeley.com/datasets/8jtfk9szbg/3 | 13,306 | black spot 3,000, downy mildew 1,102, powdery mildew 1,000, rose mosaic 1,000, rose rust 1,000, insect hole 2,360, **fresh/healthy 3,844** |
| RoseLeafInsight, v2 | https://data.mendeley.com/datasets/8chrjdxn79 | 3,228 | **healthy**, black spot, insect hole, yellow mosaic virus |
| RoseLeafVision | https://data.mendeley.com/datasets/yt96x47dc7 | 2,458 | black spot 335, downy mildew 316, dry leaf 712, **healthy 668**, insect hole |
| Rose Leaf Disease Detection | https://data.mendeley.com/datasets/mdtpp2cmj4 | 2,048 | black spot, downy mildew, insect infected, **healthy** |
| Comprehensive Rose Leaf Disease (same author as Multifaceted, likely overlap) | https://data.mendeley.com/datasets/x2ts5kh9xs | ? | black spot, downy mildew, insect hole, powdery mildew, rose mosaic, rose rust |
| Rose diseases: symptoms and control (to check) | https://data.mendeley.com/datasets/hmjtdzkfh3 | ? | not known yet |
| Rose / Hibiscus / Marigold (rose part) | https://data.mendeley.com/datasets/2vzp6ss7vg | 3,010 | healthy, diseased |

Rose classes we can build: **healthy, black spot, downy mildew, powdery mildew, rust, mosaic virus** (merge "rose mosaic" + "yellow mosaic virus"), and **insect damage** (shown as a pest, not a disease). Drop "dry leaf".
Black spot and downy mildew come from 4 sources; powdery mildew and rust from one author only, so they will be tier B until tested locally.
All from Bangladesh (Daffodil International University and others): test on local Palghar rose photos.

## 4. Money plant (Epipremnum aureum)

| Dataset | Link | Photos | Classes |
|---|---|---|---|
| Money plant disease atlas (Biswas et al., Data in Brief 2025) | https://www.ncbi.nlm.nih.gov/pmc/articles/PMC11729688/ | ? | bacterial wilt, manganese toxicity, **healthy** |
| Kotwal et al., v4 (NOT v3, removed) | https://data.mendeley.com/datasets/kd8hs7ch6t/4 | 4,304 | **healthy 2,060**, unhealthy 1,515, yellow leaf |

## 5. Lemon / citrus: add a healthy class (and more diseases)

The current model has citrus canker and citrus greening only, with **no healthy citrus class**.

| Dataset | Link | Photos | Classes |
|---|---|---|---|
| LLD: Lemon Leaf Disease (main) | https://data.mendeley.com/datasets/9ywvpv3xtg | 4,775 | 9 classes, **healthy 496** |
| LemonLENS, v2 | https://data.mendeley.com/datasets/ccwh64fr2r/2 | 4,500 (500 per class) | 9 classes incl. **healthy** |
| BDLemonLeaf, v6 | https://data.mendeley.com/datasets/643f5bbc2t | 3,431 | **healthy 221** + 12 disease classes |
| Lemon canker vs healthy | https://data.mendeley.com/datasets/bf379xwcx3 | 949 | canker 580, **healthy 369** |
| Citrus leaves (Rauf et al., Pakistan) | https://data.mendeley.com/datasets/3f83gxmv57 | 609 leaves | black spot, canker, greening, melanose, **healthy** |

Daffodil lemon classes: anthracnose, bacterial blight, citrus canker, curl virus, deficiency, dry leaf, healthy, sooty mould, spider mites.
Check LLD and LemonLENS for duplicate photos (same university) before splitting train/test.

## Download (lean set, started 2026-12-06)

`python scripts/dl_new_plants.py` downloads 17 datasets, about 15.2 GB, into `data/raw/new/<plant>/<dataset id>/`.
It keeps original photos only, shrinks them to 512 px and deletes each zip, so the result is about 2 GB on disk.
It can be stopped and restarted at any time. Progress: `data/raw/new/download.log`; photo counts: `data/raw/new/summary.txt`.
Measured speed from Mendeley: about 0.5 MB/s per connection (the script uses 4 connections per zip).
Left out to save time and disk: Chittagong mango set (10.3 GB, red rust), RoseLeafVision, rose hmjtdzkfh3, LemonLENS,
lemon canker-vs-healthy, Rose/Hibiscus/Marigold, 7-species medicinal set.

### Result (finished 2026-12-06, about 2 hours)

| Plant | Photos (before duplicate removal) | Healthy | Notes |
|---|---|---|---|
| Mango | ~25,800 from 7 sets | ~4,100 | MLDID (jpwtpv2c4s) and MLD-BD (rjr2jvhdfy, 2 copies) look like the same photos: dedupe. 12,000 augmented MLD-BD copies were deleted. |
| Rose | 18,000 from 3 sets | ~6,300 | mdtpp2cmj4 black spot left out: its 432 files are named "augmented_*". |
| Lemon | ~11,900 leaves from 3 sets | 775 | Few healthy photos compared with diseased: check healthy false alarms. Fruit photos in 3f83gxmv57 are not for training. |
| Money plant | 1,733 | 855 | Some files with the same name but different extension overlapped; fine. |
| Hibiscus | 1,645 (1,165 + 480) | 713 | 5g238dv4ht hibiscus (1,328) has no disease labels and the backgrounds are removed: not usable for disease classes. |

Extra photos in the same zips: jackfruit (6 classes), cashew (2), tomato (7), gourd, papaya, zucchini (no labels).
Per-folder counts: `data/raw/new/summary.txt`.

## Cleaning (done 2026-12-06): `scripts/build_dataset4.py` -> `data/processed4`

57,561 labelled photos -> 37,746 kept; dataset now 127,548 photos, 156 classes (32 new). Report: `data/processed4/clean_report.txt`.
- Duplicates: 16,173 removed (the same photo ships in several datasets; mango has 5-7 overlapping sources). 256-bit hash + pixel
  check on leaf pixels only. A first version with a 64-bit hash wrongly matched different leaves; checked by eye and replaced.
- Label conflicts: 865 photos removed. Real: e.g. one rose photo is "downy mildew" in one dataset and "black spot" in another.
  Rose black spot vs downy mildew labels are not reliable between datasets.
- Blank / very blurry: 127 removed.
- Leaf masks (scripts/leafmask.py): plain 44,959, grabcut 11,307, full-frame 1,168. Used by `train.py --bg_p` to swap the background.
- Split by cluster (same-leaf photos stay together): train / val / `test_new`. `test_new` is lab-style (leaf on plain background),
  NOT field accuracy. `assign_tiers.py` lets it lower a tier but never raise one.
- New-class tier: A only with >= 3 independent sources left after cleaning, else B.
- Weak classes: money_plant__yellow_leaf (47 train photos), citrus bacterial_blight (90), hibiscus leaf_spot, all single-source classes.

## Not in this round
- Kaner (oleander): dropped by decision 2026-12-06. No disease dataset exists.
- Periwinkle (sadafuli): no dataset. Use it in the demo to show the "Not sure what type of leaf this is" answer.
- Tulsi: Medicinal Plant Leaf Disease Dataset https://data.mendeley.com/datasets/ncg7kk3gwx (823 tulsi photos). Maybe later.

## Rules so healthy leaves are not called diseased
1. Every plant has a healthy class, from two or more sources.
2. Use datasets that contain both healthy and diseased photos of the same plant, so the model cannot learn "this background = disease".
3. Not-a-disease labels (dry, old, senescent, wrinkled, insect hole) are merged or dropped, never shown as a disease.
4. Collect 30-50 local healthy photos per plant as a test set; report the healthy-to-diseased false alarm rate per plant.
5. In the app, show a disease only when it clearly beats the healthy class; otherwise say "Looks healthy".
