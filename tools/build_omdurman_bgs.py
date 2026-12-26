import os
import numpy as np
from PIL import Image, ImageFilter

OMD_DIR = r"D:\Projects\superzol\Omdurman"
OUT_DIR = r"D:\Projects\superzol\SuperZolGodot\art\v2"
os.makedirs(OUT_DIR, exist_ok=True)


def crop_vertical_to_panel(img: Image.Image, target_w: int, target_h: int, center_y_frac: float) -> Image.Image:
    """Scale portrait landmark illustration to target_w and crop vertically around the building/street."""
    im = img.convert("RGB")
    w, h = im.size
    scale = target_w / float(w)
    nh = int(round(h * scale))
    im = im.resize((target_w, nh), Image.Resampling.LANCZOS)
    cy = int(nh * center_y_frac)
    y0 = max(0, min(nh - target_h, cy - target_h // 2))
    return im.crop((0, y0, target_w, y0 + target_h))


def blend_horizontal(panels: list[Image.Image], overlap: int = 120) -> Image.Image:
    """Seamlessly feather-blend a list of same-height RGB images horizontally into a wide panorama."""
    h = panels[0].height
    total_w = sum(p.width for p in panels) - overlap * (len(panels) - 1)
    canvas = np.zeros((h, total_w, 3), dtype=np.float32)
    weight = np.zeros((h, total_w, 1), dtype=np.float32)

    x = 0
    for idx, p in enumerate(panels):
        arr = np.array(p, dtype=np.float32)
        pw = p.width
        w_mask = np.ones((h, pw, 1), dtype=np.float32)
        if idx > 0:
            ramp = np.linspace(0.0, 1.0, overlap, dtype=np.float32).reshape(1, overlap, 1)
            w_mask[:, :overlap, :] = ramp
        if idx < len(panels) - 1:
            ramp = np.linspace(1.0, 0.0, overlap, dtype=np.float32).reshape(1, overlap, 1)
            w_mask[:, pw - overlap:, :] = ramp

        canvas[:, x:x + pw, :] += arr * w_mask
        weight[:, x:x + pw, :] += w_mask
        x += pw - overlap

    out = np.clip(canvas / np.maximum(weight, 1e-5), 0, 255).astype(np.uint8)
    return Image.fromarray(out, mode="RGB")


def build_omdurman_day():
    H = 720
    # 1. Omdurman Post Office Clock Tower (portrait -> focus on clock tower & street)
    post = Image.open(os.path.join(OMD_DIR, "1798243883533.jpg"))
    p_post = crop_vertical_to_panel(post, 680, H, 0.56)

    # 2. Omdurman Teaching Hospital (already 16:9 widescreen!)
    hosp = Image.open(os.path.join(OMD_DIR, "1798243876841.jpg")).convert("RGB")
    hosp_w = int(round(hosp.width * (H / float(hosp.height))))
    p_hosp = hosp.resize((hosp_w, H), Image.Resampling.LANCZOS)

    # 3. Al-Yaqeen Hypermarket (portrait -> focus on storefront, tuk-tuks & street)
    yaqeen = Image.open(os.path.join(OMD_DIR, "1798242308312.jpg"))
    p_yaqeen = crop_vertical_to_panel(yaqeen, 740, H, 0.55)

    pano = blend_horizontal([p_post, p_hosp, p_yaqeen], overlap=110)
    # Resize to crisp 2560x720 panoramic backdrop
    pano = pano.resize((2560, 720), Image.Resampling.LANCZOS)
    dst = os.path.join(OUT_DIR, "bg_omdurman_day.jpg")
    pano.save(dst, "JPEG", quality=92, optimize=True)
    print(f"Saved Omdurman Day Panorama: {dst} ({pano.size})")


def build_omdurman_night():
    H = 720
    # Blend Al-Tuhami Medical Center night street with our moonlit Omdurman skyline!
    tuhami = Image.open(os.path.join(OMD_DIR, "1798242364543.jpg"))
    p_tuhami = crop_vertical_to_panel(tuhami, 760, H, 0.52)

    moon_bg = Image.open(os.path.join(OUT_DIR, "bg_omdurman.jpg")).convert("RGB").resize((1280, H), Image.Resampling.LANCZOS)
    moon_mirror = moon_bg.transpose(Image.Transpose.FLIP_LEFT_RIGHT)

    pano = blend_horizontal([moon_bg, p_tuhami, moon_mirror], overlap=130)
    pano = pano.resize((2560, 720), Image.Resampling.LANCZOS)
    dst = os.path.join(OUT_DIR, "bg_omdurman_night.jpg")
    pano.save(dst, "JPEG", quality=92, optimize=True)
    print(f"Saved Omdurman Night Panorama: {dst} ({pano.size})")


if __name__ == "__main__":
    build_omdurman_day()
    build_omdurman_night()
