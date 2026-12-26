import os
import glob
from collections import deque
import numpy as np
from PIL import Image

ARTIFACT_DIR = r"C:\Users\Mohamed Omer\.gemini\antigravity\brain\b2701d91-bfda-4a3e-ad24-40066c27f891"
OUT_DIR = r"d:\Projects\superzol\SuperZolGodot\art\v2"
os.makedirs(OUT_DIR, exist_ok=True)


def find_latest(prefix: str) -> str:
    matches = sorted(glob.glob(os.path.join(ARTIFACT_DIR, f"{prefix}*.jpg")))
    if not matches:
        raise FileNotFoundError(f"No file found for prefix {prefix}")
    return matches[-1]


def remove_bg_floodfill(cell_rgb: Image.Image, thresh: int = 26) -> Image.Image:
    """Remove exterior white background via BFS flood-fill from borders, preserving interior whites."""
    arr = np.array(cell_rgb.convert("RGBA"), dtype=np.uint8)
    h, w, _ = arr.shape
    r, g, b = arr[:, :, 0].astype(np.int16), arr[:, :, 1].astype(np.int16), arr[:, :, 2].astype(np.int16)

    # Distance from pure white (255, 255, 255)
    dist = np.maximum(np.maximum(255 - r, 255 - g), 255 - b)
    # Also check saturation (max - min) so light colored outlines aren't eaten
    sat = np.maximum(np.maximum(r, g), b) - np.minimum(np.minimum(r, g), b)
    is_bg_candidate = (dist <= thresh) & (sat <= 22)

    visited = np.zeros((h, w), dtype=bool)
    q = deque()

    # Seed from all 4 borders
    for x in range(w):
        if is_bg_candidate[0, x]:
            visited[0, x] = True
            q.append((0, x))
        if is_bg_candidate[h - 1, x]:
            visited[h - 1, x] = True
            q.append((h - 1, x))
    for y in range(h):
        if is_bg_candidate[y, 0]:
            visited[y, 0] = True
            q.append((y, 0))
        if is_bg_candidate[y, w - 1]:
            visited[y, w - 1] = True
            q.append((y, w - 1))

    while q:
        cy, cx = q.popleft()
        for ny, nx in ((cy - 1, cx), (cy + 1, cx), (cy, cx - 1), (cy, cx + 1)):
            if 0 <= ny < h and 0 <= nx < w and not visited[ny, nx] and is_bg_candidate[ny, nx]:
                visited[ny, nx] = True
                q.append((ny, nx))

    # Also remove tiny enclosed pure-white pockets between legs/arms?
    # Better: check very bright near-white pixels bordering visited background for 1px soft feather
    alpha = np.where(visited, 0, 255).astype(np.uint8)

    # Soften 1-pixel fringe adjacent to transparent background where pixel is very bright
    bg_mask = visited
    dilated = np.zeros_like(bg_mask)
    dilated[1:, :] |= bg_mask[:-1, :]
    dilated[:-1, :] |= bg_mask[1:, :]
    dilated[:, 1:] |= bg_mask[:, :-1]
    dilated[:, :-1] |= bg_mask[:, 1:]
    fringe = dilated & (~bg_mask) & (dist <= 65) & (sat <= 35)
    alpha[fringe] = np.clip((dist[fringe].astype(np.float32) / 65.0) * 255.0, 0, 255).astype(np.uint8)

    # Clean up tiny isolated speckles outside main character
    arr[:, :, 3] = alpha
    return Image.fromarray(arr, mode="RGBA")


def process_sheet(src_path: str, dst_path: str, cols: int = 4, rows: int = 2, cell_size: int = 256, target_h: int = 216):
    im = Image.open(src_path).convert("RGB")
    rgba_full = remove_bg_floodfill(im, thresh=28)
    arr = np.array(rgba_full)
    alpha = arr[:, :, 3] > 20
    H, W = alpha.shape

    # Find connected components (using 4x downsampled mask for instant BFS, then exact bbox)
    scale_ds = 2
    small = alpha[::scale_ds, ::scale_ds]
    sh, sw = small.shape
    labels = np.zeros((sh, sw), dtype=np.int32)
    comps = []
    cur_label = 0
    for y in range(sh):
        for x in range(sw):
            if small[y, x] and labels[y, x] == 0:
                cur_label += 1
                q = deque([(y, x)])
                labels[y, x] = cur_label
                min_x = max_x = x
                min_y = max_y = y
                count = 0
                while q:
                    cy, cx = q.popleft()
                    count += 1
                    if cx < min_x: min_x = cx
                    if cx > max_x: max_x = cx
                    if cy < min_y: min_y = cy
                    if cy > max_y: max_y = cy
                    for ny, nx in ((cy-1,cx),(cy+1,cx),(cy,cx-1),(cy,cx+1),(cy-1,cx-1),(cy-1,cx+1),(cy+1,cx-1),(cy+1,cx+1)):
                        if 0 <= ny < sh and 0 <= nx < sw and small[ny, nx] and labels[ny, nx] == 0:
                            labels[ny, nx] = cur_label
                            q.append((ny, nx))
                if count > 400:
                    comps.append((count, cur_label, min_x, min_y, max_x, max_y))

    # Keep the top (rows * cols) largest components
    comps.sort(key=lambda t: t[0], reverse=True)
    comps = comps[:rows * cols]

    # Sort into rows by vertical center, then within each row by horizontal center
    comps.sort(key=lambda t: (t[3] + t[5]) * 0.5)
    ordered = []
    for r in range(rows):
        row_comps = comps[r * cols:(r + 1) * cols]
        row_comps.sort(key=lambda t: (t[2] + t[4]) * 0.5)
        ordered.extend(row_comps)

    out = Image.new("RGBA", (cols * cell_size, rows * cell_size), (0, 0, 0, 0))
    for idx, (count, lbl, mx0, my0, mx1, my1) in enumerate(ordered):
        r, c = divmod(idx, cols)
        x0 = max(0, mx0 * scale_ds - 4)
        y0 = max(0, my0 * scale_ds - 4)
        x1 = min(W, (mx1 + 1) * scale_ds + 4)
        y1 = min(H, (my1 + 1) * scale_ds + 4)

        # Mask out pixels belonging to any OTHER large component inside this bbox
        sub_arr = arr[y0:y1, x0:x1].copy()
        # Upsample component mask
        mask_small = (labels[max(0, my0-2):min(sh, my1+3), max(0, mx0-2):min(sw, mx1+3)] == lbl)
        # Simpler exact check per pixel via nearest small-grid label
        yy = np.clip(np.arange(y0, y1) // scale_ds, 0, sh - 1)
        xx = np.clip(np.arange(x0, x1) // scale_ds, 0, sw - 1)
        lbl_grid = labels[np.ix_(yy, xx)]
        # Keep pixels belonging to lbl or small nearby fragments (lbl_grid == 0) that aren't another major comp
        other_major = np.isin(lbl_grid, [t[1] for t in ordered if t[1] != lbl])
        sub_arr[other_major, 3] = 0

        cropped = Image.fromarray(sub_arr, mode="RGBA")
        bbox = cropped.getbbox()
        if not bbox:
            continue
        cropped = cropped.crop(bbox)
        bw, bh = cropped.size

        scale = min(target_h / float(bh), (cell_size - 12) / float(bw))
        nw = max(1, int(round(bw * scale)))
        nh = max(1, int(round(bh * scale)))
        resized = cropped.resize((nw, nh), Image.Resampling.LANCZOS)

        px = c * cell_size + (cell_size - nw) // 2
        py = r * cell_size + (cell_size - 8 - nh)
        out.paste(resized, (px, py), resized)

    out.save(dst_path, "PNG", optimize=True)
    print(f"Saved sprite sheet: {dst_path} ({out.size}, {len(ordered)} sprites)")


def process_backgrounds():
    for name in ("bg_nile", "bg_meroe", "bg_savanna", "bg_omdurman"):
        src = find_latest(name)
        im = Image.open(src).convert("RGB")
        im = im.resize((1280, 720), Image.Resampling.LANCZOS)
        dst = os.path.join(OUT_DIR, f"{name}.jpg")
        im.save(dst, "JPEG", quality=92, optimize=True)
        print(f"Saved background: {dst} ({im.size})")

    # App icon (prefer authentic superzol_app_icon)
    try:
        icon_src = find_latest("superzol_app_icon")
    except FileNotFoundError:
        icon_src = find_latest("super_zol_app_icon")
    icon = Image.open(icon_src).convert("RGB").resize((512, 512), Image.Resampling.LANCZOS)
    icon_dst = os.path.join(OUT_DIR, "app_icon.png")
    icon.save(icon_dst, "PNG", optimize=True)
    print(f"Saved app icon: {icon_dst}")


if __name__ == "__main__":
    process_backgrounds()
    process_sheet(find_latest("superzol_sprite_sheet"), os.path.join(OUT_DIR, "hero_v3.png"), cols=4, rows=2, cell_size=256, target_h=214)
    process_sheet(find_latest("dove_sprite_sheet_aligned"), os.path.join(OUT_DIR, "dove_v3.png"), cols=2, rows=1, cell_size=256, target_h=190)
    process_sheet(find_latest("enemies_sheet"), os.path.join(OUT_DIR, "enemies_v2.png"), cols=4, rows=2, cell_size=256, target_h=216)
