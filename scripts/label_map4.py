"""Label mapping for the new demo plants (run 5): mango, rose, citrus/lemon, hibiscus, money plant.

Canonical class = '<crop>__<condition>', same scheme as label_map.py / label_map3.py.
label_for(dataset_id, folders) -> canonical label, or None when the folder is deliberately excluded.
`folders` = folder names between the dataset root and the photo, e.g. ["Mango_V2", "Mango_V2", "Main image File", "Healthy"].
The LAST folder that appears in the dataset's table decides the label; a folder in the table with value None excludes it.
Datasets, links and reasons: docs/new_plants_plan.md
"""
import re

GENERIC = "diseased_unnamed"  # 'looks diseased, cannot name it' (global class used since run 4)


def norm(s):
    return re.sub(r"[^a-z0-9]+", " ", s.lower()).strip()


# ---- mango -------------------------------------------------------------------------------------
MANGO = {
    "anthracnose": "mango__anthracnose", "mango anthracnose": "mango__anthracnose",
    "bacterial canker": "mango__bacterial_canker",
    "cutting weevil": "mango__cutting_weevil",
    "die back": "mango__die_back", "die black": "mango__die_back", "mango die back": "mango__die_back",
    "gall midge": "mango__gall_midge", "gall mid": "mango__gall_midge", "mango gall midge": "mango__gall_midge",
    "powdery mildew": "mango__powdery_mildew", "mango powdery mildew": "mango__powdery_mildew",
    "sooty mould": "mango__sooty_mould", "mango sooty mould": "mango__sooty_mould",
    "healthy": "mango__healthy", "mango healthy": "mango__healthy",
}
# the multi-crop set (3xd9n7jpc8) holds cashew / jackfruit / tomato too: only its 'mango leaf' folder is used
MANGO_MULTI = dict(MANGO, **{"cashew leaf": None, "jackfruit leaf": None, "tomato leaf": None})

# ---- rose --------------------------------------------------------------------------------------
ROSE = {
    "black spot": "rose__black_spot",
    "downy mildew": "rose__downy_mildew",
    "powdery mildew": "rose__powdery_mildew",
    "rose rust": "rose__rust",
    "rose mosaic": "rose__mosaic_virus", "yellow mosaic virus": "rose__mosaic_virus",
    "insect hole": "rose__insect_damage", "insects infected": "rose__insect_damage",
    "fresh leaf": "rose__healthy", "healthy leaf": "rose__healthy", "pure": "rose__healthy",
}

# ---- citrus / lemon ------------------------------------------------------------------------------
# Pests (mites, leaf miner) are merged into one 'pest damage' class. Deficiency, dry leaf and the unclear 'yellow spot'
# are left out; fruit folders are left out (the app is for leaves).
CITRUS_RAUF = {  # 3f83gxmv57 (Pakistan): Leaves/<class>, Fruits/<class>
    "fruits": None,
    "black spot": "citrus__black_spot", "melanose": "citrus__melanose", "canker": "citrus__canker",
    "greening": "citrus__greening", "healthy": "citrus__healthy",
}
CITRUS_BDLEMON = {  # 643f5bbc2t (Bangladesh): Disease/<class>, Raw Image/Healthy
    "anthracnose": "citrus__anthracnose", "bacterial blight": "citrus__bacterial_blight",
    "black spot": "citrus__black_spot", "citrus canker": "citrus__canker",
    "citrus hindu mite": "citrus__pest_damage", "citrus leafminer": "citrus__pest_damage",
    "spider mites": "citrus__pest_damage", "curl leaf": "citrus__leaf_curl",
    "deficiency": None, "dry leaf": None, "greening": "citrus__greening", "melanose": "citrus__melanose",
    "healthy": "citrus__healthy",
}
CITRUS_LLD = {  # 9ywvpv3xtg (Bangladesh)
    "algal leaf spot": "citrus__algal_leaf_spot", "black spot": "citrus__black_spot",
    "citrus canker": "citrus__canker", "citrus pest": "citrus__pest_damage", "citrus scab": "citrus__scab",
    "greening": "citrus__greening", "healthy leaf": "citrus__healthy", "leaf curl": "citrus__leaf_curl",
    "yellow spot": None,
}

# ---- hibiscus ----------------------------------------------------------------------------------
# Judgement calls (the public labels are vague, see docs/new_plants_plan.md):
#  * 'mild edge damage' and 'senescent' (old leaf) are cosmetic, not disease -> healthy, so ordinary imperfect leaves
#    are not reported as diseased;
#  * 'citrus spot', 'early mild spotting', 'fungal infected' -> leaf spot;
#  * 'slightly diseased', 'wrinkled' and the binary set's 'diseased' -> the generic 'diseased, not identified' class.
HIBISCUS_5BZY = {
    "healthy": "hibiscus__healthy", "mild edge damage": "hibiscus__healthy", "senescent": "hibiscus__healthy",
    "citruspot": "hibiscus__leaf_spot", "early mild spotting": "hibiscus__leaf_spot",
    "fungal infected": "hibiscus__leaf_spot",
    "slightly diseased": GENERIC, "wrinkled leaf": GENERIC,
}
HIBISCUS_WWPX = {"healthy leaf": "hibiscus__healthy", "diseased leaf": GENERIC}
# tea folders ('tea algal spot', ...) are not in the table -> they fall through to None below

# ---- money plant -------------------------------------------------------------------------------
MONEY = {
    "healthy": "money_plant__healthy", "un healthy": "money_plant__unhealthy_leaf",
    "yellow leaf": "money_plant__yellow_leaf",
}

TABLES = {
    "hxsnvwty3r": MANGO, "6dvpywm2m2": MANGO, "7ghdbftp54": MANGO, "rjr2jvhdfy": MANGO, "fn8dgf4hb5": MANGO,
    "jpwtpv2c4s": MANGO, "3xd9n7jpc8": MANGO_MULTI,
    "8jtfk9szbg": ROSE, "8chrjdxn79": ROSE, "mdtpp2cmj4": ROSE,
    "3f83gxmv57": CITRUS_RAUF, "643f5bbc2t": CITRUS_BDLEMON, "9ywvpv3xtg": CITRUS_LLD,
    "5bzy89brkv": HIBISCUS_5BZY, "wwpxmwdd7v": HIBISCUS_WWPX,
    "kd8hs7ch6t": MONEY,
}
# datasets where the 'Tea ...' folders etc. must NOT fall back to a guess
STRICT = set(TABLES)


def label_for(dsid, folders):
    table = TABLES[dsid]
    label, hit = None, False
    for f in folders:
        n = norm(f)
        if n in table:
            if table[n] is None:  # an excluded folder excludes everything below it
                return None
            label, hit = table[n], True
    if dsid == "3xd9n7jpc8":  # multi-crop: only photos under 'mango leaf' count
        if not any(norm(f) == "mango leaf" for f in folders):
            return None
    return label if hit else None
