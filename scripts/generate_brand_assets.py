#!/usr/bin/env python3
"""
InjaDesk Unified Cross-Platform Brand Asset Pipeline
----------------------------------------------------
Single Source of Truth asset generator for Windows, Android, macOS, Linux, and iOS.
Consumes the official master transparent icons from `assets/brand/` and generates:
  1. Multi-resolution Windows app icons (`app_icon.ico`, `res/icon.ico`)
  2. Dual Light & Dark System Tray icons matching `System_Tray.jpeg` (`tray-icon-light.ico`, `tray-icon-dark.ico`, `tray-icon.ico`, macOS tray PNGs)
  3. Distinct Desktop Remote Shortcut icon (`shortcut-remote.ico`) so direct desktop shortcuts never visually clash with the main app icon
  4. Android mipmap launcher icons (`mdpi`..`xxxhdpi`) and adaptive foreground icon
  5. Linux & macOS standard PNG icon sizes (`32`, `64`, `128`, `256`, `512`)
  6. Flutter UI brand assets (`flutter/assets/injadesk/` and `flutter/assets/icon.svg`)
"""

from __future__ import annotations

import shutil
from pathlib import Path
from PIL import Image, ImageDraw, ImageFilter

REPO_ROOT = Path(__file__).resolve().parent.parent
BRAND_DIR = REPO_ROOT / "assets" / "brand"
RES_DIR = REPO_ROOT / "res"
FLUTTER_ASSETS = REPO_ROOT / "flutter" / "assets"
FLUTTER_INJA_ASSETS = FLUTTER_ASSETS / "injadesk"
WIN_RES_DIR = REPO_ROOT / "flutter" / "windows" / "runner" / "resources"
ANDROID_RES_DIR = REPO_ROOT / "flutter" / "android" / "app" / "src" / "main" / "res"

ICO_SIZES = [(16, 16), (24, 24), (32, 32), (48, 48), (64, 64), (128, 128), (256, 256)]
TRAY_ICO_SIZES = [(16, 16), (24, 24), (32, 32), (48, 48), (64, 64)]


def draw_rounded_tray_icon(theme: str, size: int = 512) -> Image.Image:
    """
    Renders the crisp simplified `iD` System Tray icon matching `assets/brand/System_Tray.jpeg`:
      - Light theme (for light taskbar): Cyan `#00B4D8` stem, Violet `#7E3AF2` dot, Deep Navy `#0D121F` bold `D`
      - Dark theme  (for dark taskbar):  Cyan `#00C2E6` stem, Lighter Violet `#A855F7` dot, Pure White `#FFFFFF` bold `D`
    Drawn at 512x512 with supersampled anti-aliasing so 16x16 and 32x32 stay razor-sharp.
    """
    scale = 2
    s = size * scale
    img = Image.new("RGBA", (s, s), (0, 0, 0, 0))
    draw = ImageDraw.Draw(img)

    if theme == "dark":
        c_stem = (0, 194, 230, 255)      # Bright Electric Cyan
        c_dot = (168, 85, 247, 255)      # Lighter Violet dot per System_Tray.jpeg
        c_d = (255, 255, 255, 255)       # Crisp White D
    else:
        c_stem = (0, 180, 216, 255)      # Official Electric Cyan #00B4D8
        c_dot = (126, 58, 242, 255)      # Official Violet #7E3AF2
        c_d = (13, 18, 31, 255)          # Official Deep Navy #0D121F

    def px(v: float) -> int:
        return int(round(v * s))

    # Bold thick 'D' matching System_Tray.jpeg:
    # Clean C-shaped arc with horizontal bottom bar meeting the cyan 'i' stem flush at bottom
    d_mask = Image.new("L", (s, s), 0)
    dm = ImageDraw.Draw(d_mask)

    top = px(0.14)
    bot = px(0.86)
    stroke = px(0.155)
    stem_left = px(0.14)
    stem_right = px(0.32)
    outer_r = (bot - top) // 2
    cx = px(0.51)
    cy = (top + bot) // 2

    # Outer stadium right half + straight horizontal top/bottom arms
    dm.ellipse([cx - outer_r, top, cx + outer_r, bot], fill=255)
    # Trim left side of outer circle smoothly at x=0.45 for top arm, x=0.28 for bottom arm
    dm.rectangle([0, 0, px(0.45), cy], fill=0)
    dm.rectangle([0, cy, stem_right - px(0.02), s], fill=0)
    # Connect bottom horizontal bar seamlessly from right edge of 'i' stem into bottom of circle
    dm.rectangle([stem_right - px(0.02), bot - stroke, cx, bot], fill=255)

    # Inner cutout circle + left opening
    in_r = outer_r - stroke
    dm.ellipse([cx - in_r, cy - in_r, cx + in_r, cy + in_r], fill=0)
    dm.rectangle([0, top + stroke, cx, bot - stroke], fill=0)

    d_layer = Image.new("RGBA", (s, s), c_d)
    img.paste(d_layer, (0, 0), d_mask)

    # Cyan 'i' vertical rounded stem (flush with bottom of D)
    draw.rounded_rectangle(
        [stem_left, px(0.365), stem_right, bot],
        radius=px(0.055),
        fill=c_stem,
    )

    # Violet 'i' dot centered over stem
    dot_cx = (stem_left + stem_right) // 2
    dot_cy = px(0.225)
    dot_r = px(0.095)
    draw.ellipse(
        [dot_cx - dot_r, dot_cy - dot_r, dot_cx + dot_r, dot_cy + dot_r],
        fill=c_dot,
    )

    return img.resize((size, size), Image.Resampling.LANCZOS)


def strip_outer_white_background(img: Image.Image, threshold: int = 246) -> Image.Image:
    """
    Flood-fills near-white pixels connected to the outer border to alpha=0
    while preserving any intentional white interior counters (like inside the 'D').
    """
    rgba = img.convert("RGBA").copy()
    w, h = rgba.size
    pix = rgba.load()
    visited = bytearray(w * h)
    stack: list[tuple[int, int]] = []

    def is_bg(x: int, y: int) -> bool:
        r, g, b, a = pix[x, y]
        return a == 0 or (r >= threshold and g >= threshold and b >= threshold)

    for x in range(w):
        for y in (0, h - 1):
            if is_bg(x, y):
                stack.append((x, y))
    for y in range(h):
        for x in (0, w - 1):
            if is_bg(x, y):
                stack.append((x, y))

    while stack:
        cx, cy = stack.pop()
        idx = cy * w + cx
        if visited[idx]:
            continue
        visited[idx] = 1
        pix[cx, cy] = (0, 0, 0, 0)
        for nx, ny in ((cx - 1, cy), (cx + 1, cy), (cx, cy - 1), (cx, cy + 1)):
            if 0 <= nx < w and 0 <= ny < h and not visited[ny * w + nx] and is_bg(nx, ny):
                stack.append((nx, ny))

    # Tightly crop to non-transparent bounding box and center in a clean square
    bbox = rgba.getbbox()
    if not bbox:
        return rgba
    cropped = rgba.crop(bbox)
    side = max(cropped.width, cropped.height)
    square = Image.new("RGBA", (side, side), (0, 0, 0, 0))
    square.alpha_composite(cropped, ((side - cropped.width) // 2, (side - cropped.height) // 2))
    return square


def draw_remote_shortcut_icon(master_icon: Image.Image, size: int = 512) -> Image.Image:
    """
    Creates a visually distinct Desktop Remote Shortcut icon (Spec 7.4):
    Soft pastel-indigo frosted squircle badge + compact inJaDesk glyph + emerald quick-connect arrow pill
    so users immediately distinguish a Direct Remote Shortcut from the main inJaDesk launcher.
    """
    canvas = Image.new("RGBA", (size, size), (0, 0, 0, 0))
    draw = ImageDraw.Draw(canvas)

    pad = int(size * 0.04)
    radius = int(size * 0.24)
    draw.rounded_rectangle(
        [pad, pad, size - pad, size - pad],
        radius=radius,
        fill=(244, 247, 255, 255),
        outline=(126, 58, 242, 235),
        width=max(4, int(size * 0.032)),
    )

    inner_pad = int(size * 0.09)
    draw.rounded_rectangle(
        [inner_pad, inner_pad, size - inner_pad, size - inner_pad],
        radius=int(size * 0.19),
        outline=(0, 180, 216, 130),
        width=max(2, int(size * 0.015)),
    )

    glyph_size = int(size * 0.54)
    glyph = master_icon.resize((glyph_size, glyph_size), Image.Resampling.LANCZOS)
    gx = int(size * 0.19)
    gy = int(size * 0.20)
    canvas.alpha_composite(glyph, (gx, gy))

    # Emerald direct-launch badge at bottom-right corner
    badge_r = int(size * 0.17)
    cx = int(size * 0.77)
    cy = int(size * 0.77)
    halo = int(size * 0.028)
    draw.ellipse(
        [cx - badge_r - halo, cy - badge_r - halo, cx + badge_r + halo, cy + badge_r + halo],
        fill=(255, 255, 255, 255),
    )
    draw.ellipse(
        [cx - badge_r, cy - badge_r, cx + badge_r, cy + badge_r],
        fill=(16, 185, 129, 255),
    )
    arrow_w = int(badge_r * 0.45)
    arrow_h = int(badge_r * 0.48)
    draw.polygon(
        [
            (cx - arrow_w // 2, cy - arrow_h),
            (cx + arrow_w, cy),
            (cx - arrow_w // 2, cy + arrow_h),
        ],
        fill=(255, 255, 255, 255),
    )
    return canvas


def draw_circular_white_app_icon(master_icon: Image.Image, size: int = 512) -> Image.Image:
    """
    Renders the Windows/Desktop shortcut & executable icon with a crisp solid pure-white
    circular background (`#FFFFFF`) and the official `iD` brand logo enlarged to the
    maximum optically safe fill inside the circle (4x supersampled for razor-sharp edges
    from 16x16 taskbar icons up to 256x256 desktop shortcuts on any wallpaper).
    """
    scale = 4
    s = size * scale
    canvas = Image.new("RGBA", (s, s), (0, 0, 0, 0))
    draw = ImageDraw.Draw(canvas)

    # Fill 97% of the icon canvas with a crisp solid white circle + subtle hairline rim
    pad = int(round(s * 0.015))
    rim_w = max(4, int(round(s * 0.008)))
    draw.ellipse(
        [pad, pad, s - pad - 1, s - pad - 1],
        fill=(255, 255, 255, 255),
        outline=(226, 232, 240, 255),
        width=rim_w,
    )

    # Enlarge the brand glyph to the maximum balanced fill that stays cleanly inside the circle.
    # Tight bounding-box width/height of `iD` has diagonal corners; 75% width fits edge-to-edge
    # inside a 97% circle with crisp visual dominance and zero clipping.
    glyph_w = int(round(s * 0.74))
    glyph = master_icon.resize((glyph_w, glyph_w), Image.Resampling.LANCZOS)
    # Slight rightward optical shift (+1%) balances the visual weight of the bold 'D' vs thin 'i'
    gx = (s - glyph_w) // 2 + int(round(s * 0.008))
    gy = (s - glyph_w) // 2
    canvas.alpha_composite(glyph, (gx, gy))

    return canvas.resize((size, size), Image.Resampling.LANCZOS)


def draw_transparent_ui_logo(master_icon: Image.Image, size: int = 512) -> Image.Image:
    """Renders a clean transparent-background brand logo for in-app Flutter UI cards."""
    canvas = Image.new("RGBA", (size, size), (0, 0, 0, 0))
    target = int(round(size * 0.92))
    resized = master_icon.resize((target, target), Image.Resampling.LANCZOS)
    offset = (size - target) // 2
    canvas.alpha_composite(resized, (offset, offset))
    return canvas


def save_ico(img: Image.Image, dest: Path, sizes: list[tuple[int, int]]) -> None:
    dest.parent.mkdir(parents=True, exist_ok=True)
    img.save(dest, format="ICO", sizes=sizes)


def main() -> None:
    master_png_path = BRAND_DIR / "master_icon_512.png"
    master_svg_path = BRAND_DIR / "master_icon.svg"
    if not master_png_path.exists():
        raise FileNotFoundError(f"Missing master icon: {master_png_path}")

    master_raw = strip_outer_white_background(Image.open(master_png_path))
    app_master = draw_circular_white_app_icon(master_raw, 512)
    ui_logo = draw_transparent_ui_logo(master_raw, 512)

    FLUTTER_INJA_ASSETS.mkdir(parents=True, exist_ok=True)

    # 1. Windows multi-size app_icon.ico and res/icon.ico (solid white circular badge + enlarged logo)
    save_ico(app_master, WIN_RES_DIR / "app_icon.ico", ICO_SIZES)
    save_ico(app_master, RES_DIR / "icon.ico", ICO_SIZES)

    # 2. Dual Light & Dark System Tray icons (Windows + macOS + Flutter assets)
    tray_light = draw_rounded_tray_icon("light", 512)
    tray_dark = draw_rounded_tray_icon("dark", 512)
    save_ico(tray_light, RES_DIR / "tray-icon-light.ico", TRAY_ICO_SIZES)
    save_ico(tray_dark, RES_DIR / "tray-icon-dark.ico", TRAY_ICO_SIZES)
    # Default Windows tray icon uses Light/Dark balanced primary (dark taskbar is default on Win11 dark,
    # light on Win11 light; runtime tray switcher selects light/dark dynamically).
    save_ico(tray_light, RES_DIR / "tray-icon.ico", TRAY_ICO_SIZES)
    tray_light.resize((44, 44), Image.Resampling.LANCZOS).save(RES_DIR / "mac-tray-light-x2.png")
    tray_dark.resize((44, 44), Image.Resampling.LANCZOS).save(RES_DIR / "mac-tray-dark-x2.png")
    tray_light.resize((128, 128), Image.Resampling.LANCZOS).save(FLUTTER_INJA_ASSETS / "tray_light.png")
    tray_dark.resize((128, 128), Image.Resampling.LANCZOS).save(FLUTTER_INJA_ASSETS / "tray_dark.png")
    save_ico(tray_light, FLUTTER_INJA_ASSETS / "tray_light.ico", TRAY_ICO_SIZES)
    save_ico(tray_dark, FLUTTER_INJA_ASSETS / "tray_dark.ico", TRAY_ICO_SIZES)

    # 3. Distinct Desktop Remote Shortcut icon
    shortcut_img = draw_remote_shortcut_icon(master_raw, 512)
    save_ico(shortcut_img, RES_DIR / "shortcut-remote.ico", ICO_SIZES)
    save_ico(shortcut_img, FLUTTER_INJA_ASSETS / "shortcut_remote.ico", ICO_SIZES)
    shortcut_img.resize((256, 256), Image.Resampling.LANCZOS).save(
        FLUTTER_INJA_ASSETS / "shortcut_remote.png"
    )

    # 4. Linux / macOS / Desktop standard PNG icon sizes + Flutter UI logos
    app_master.save(RES_DIR / "icon.png")
    app_master.resize((512, 512), Image.Resampling.LANCZOS).save(RES_DIR / "mac-icon.png")
    app_master.resize((256, 256), Image.Resampling.LANCZOS).save(RES_DIR / "128x128@2x.png")
    app_master.resize((128, 128), Image.Resampling.LANCZOS).save(RES_DIR / "128x128.png")
    app_master.resize((64, 64), Image.Resampling.LANCZOS).save(RES_DIR / "64x64.png")
    app_master.resize((32, 32), Image.Resampling.LANCZOS).save(RES_DIR / "32x32.png")
    ui_logo.resize((256, 256), Image.Resampling.LANCZOS).save(FLUTTER_INJA_ASSETS / "app_icon.png")
    app_master.resize((256, 256), Image.Resampling.LANCZOS).save(FLUTTER_INJA_ASSETS / "app_icon_circle.png")

    # 5. Android launcher mipmaps (ready for Sub-Phase 4.6)
    android_mipmaps = {
        "mipmap-mdpi": 48,
        "mipmap-hdpi": 72,
        "mipmap-xhdpi": 96,
        "mipmap-xxhdpi": 144,
        "mipmap-xxxhdpi": 192,
    }
    for folder, px_size in android_mipmaps.items():
        out_dir = ANDROID_RES_DIR / folder
        if out_dir.exists():
            # Soft white rounded launcher tile for crisp Android home screen visibility
            tile = Image.new("RGBA", (px_size, px_size), (0, 0, 0, 0))
            d = ImageDraw.Draw(tile)
            d.rounded_rectangle(
                [0, 0, px_size - 1, px_size - 1],
                radius=int(px_size * 0.22),
                fill=(248, 250, 255, 255),
            )
            inner = int(px_size * 0.74)
            glyph = master_raw.resize((inner, inner), Image.Resampling.LANCZOS)
            off = (px_size - inner) // 2
            tile.alpha_composite(glyph, (off, off))
            tile.save(out_dir / "ic_launcher.png")

    # 6. Vector SVG + full transparent logos for Flutter UI
    if master_svg_path.exists():
        shutil.copy2(master_svg_path, FLUTTER_ASSETS / "icon.svg")
        shutil.copy2(master_svg_path, RES_DIR / "logo.svg")
        shutil.copy2(master_svg_path, FLUTTER_INJA_ASSETS / "icon.svg")
    for name in ("logo_full_trans.png", "logo_card_trans.png"):
        src = BRAND_DIR / name
        if src.exists():
            shutil.copy2(src, FLUTTER_INJA_ASSETS / name)

    print("INJADESK_BRAND_ASSETS_OK: generated Windows, Tray (Light/Dark), Shortcut, Linux, macOS, Android, and Flutter assets.")


if __name__ == "__main__":
    main()
