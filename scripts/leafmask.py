"""Classical leaf segmentation (no model download): colour distance from the photo border for plain backgrounds,
GrabCut with a colour prior for the rest. Checked by eye on 36 sample photos of the new datasets (single leaves on
white / grey / black backgrounds): clean masks on nearly all of them.

leaf_mask(bgr) -> (mask uint8 0/1, info dict)   info: kind ('plain' | 'grabcut' | 'full' | 'fail'), frac, spread
  'full' = the leaf fills the frame (close-up) or the mask failed: there is no background to replace, use the whole photo.
"""
import cv2
import numpy as np
from scipy import ndimage as ndi

MIN_FRAC, MAX_FRAC = 0.04, 0.93  # outside this range the mask is not trusted


def leaf_mask(bgr):
    H, W = bgr.shape[:2]
    lab = cv2.cvtColor(bgr, cv2.COLOR_BGR2LAB).astype(np.float32)
    b = max(4, int(0.04 * min(H, W)))
    border = np.concatenate([lab[:b].reshape(-1, 3), lab[-b:].reshape(-1, 3),
                             lab[:, :b].reshape(-1, 3), lab[:, -b:].reshape(-1, 3)])
    med = np.median(border, 0)
    spread = float(np.median(np.linalg.norm(border - med, axis=1)))
    dist = np.linalg.norm(lab - med, axis=2)
    if spread < 14:  # plain background
        d8 = np.clip(dist * 4, 0, 255).astype(np.uint8)
        thr, _ = cv2.threshold(d8, 0, 255, cv2.THRESH_BINARY + cv2.THRESH_OTSU)
        m = (d8 > max(thr, 40)).astype(np.uint8)
        kind = "plain"
    else:  # not plain: GrabCut seeded with a centre box and a green / yellow / brown colour prior
        gc = np.full((H, W), cv2.GC_PR_BGD, np.uint8)
        mx, my = int(0.08 * W), int(0.08 * H)
        gc[my:H - my, mx:W - mx] = cv2.GC_PR_FGD
        gc[:b, :] = gc[-b:, :] = gc[:, :b] = gc[:, -b:] = cv2.GC_BGD
        hsv = cv2.cvtColor(bgr, cv2.COLOR_BGR2HSV)
        leafy = (hsv[..., 0] > 10) & (hsv[..., 0] < 100) & (hsv[..., 1] > 50) & (hsv[..., 2] > 40)
        gc[(gc == cv2.GC_PR_BGD) & leafy] = cv2.GC_PR_FGD
        try:
            cv2.grabCut(bgr, gc, None, np.zeros((1, 65)), np.zeros((1, 65)), 4, cv2.GC_INIT_WITH_MASK)
        except cv2.error:
            return np.ones((H, W), np.uint8), {"kind": "fail", "frac": 1.0, "spread": spread}
        m = ((gc == cv2.GC_FGD) | (gc == cv2.GC_PR_FGD)).astype(np.uint8)
        kind = "grabcut"
    m = cv2.morphologyEx(m, cv2.MORPH_OPEN, np.ones((3, 3), np.uint8))
    m = cv2.morphologyEx(m, cv2.MORPH_CLOSE, np.ones((7, 7), np.uint8))
    m = ndi.binary_fill_holes(m).astype(np.uint8)
    lbl, n = ndi.label(m)
    if n > 1:
        sizes = ndi.sum(m, lbl, range(1, n + 1))
        m = np.isin(lbl, [i + 1 for i, sz in enumerate(sizes) if sz >= 0.1 * sizes.max()]).astype(np.uint8)
    frac = float(m.mean())
    if not (MIN_FRAC <= frac <= MAX_FRAC):
        return np.ones((H, W), np.uint8), {"kind": "full", "frac": 1.0, "spread": spread}
    return m, {"kind": kind, "frac": frac, "spread": spread}
