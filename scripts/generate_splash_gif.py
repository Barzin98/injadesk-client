#!/usr/bin/env python3
"""Generates the sleek branded animated splash GIF for libs/portable/src/res/splash.gif."""

import math
import os
from PIL import Image, ImageDraw, ImageFilter, ImageFont

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
LOGO_PATH = os.path.join(ROOT, "flutter", "assets", "injadesk", "app_icon.png")
FONT_DIR = os.path.join(ROOT, "flutter", "assets", "fonts", "vazirmatn")
OUT_GIF = os.path.join(ROOT, "libs", "portable", "src", "res", "splash.gif")
PREVIEW_PNG = "/tmp/injadesk_splash_preview.png"

# Logical Win32 popup size (rendered at 2x supersampling for razor-sharp edges)
W, H = 420, 176
SCALE = 2
SW, SH = W * SCALE, H * SCALE
FRAMES = 24
DURATION_MS = 42


def lerp(a: float, b: float, t: float) -> float:
    return a + (b - a) * t


def lerp_color(c1, c2, t: float):
    return tuple(int(round(lerp(a, b, t))) for a, b in zip(c1, c2))


def build_base_card() -> Image.Image:
    # 1. Soft porcelain-to-lavender background gradient
    base = Image.new("RGBA", (SW, SH), (248, 250, 252, 255))
    px = base.load()
    c_tl = (248, 250, 252)  # #F8FAFC
    c_br = (238, 242, 255)  # #EEF2FF
    for y in range(SH):
        ty = y / max(1, SH - 1)
        for x in range(SW):
            tx = x / max(1, SW - 1)
            t = 0.55 * tx + 0.45 * ty
            r, g, b = lerp_color(c_tl, c_br, t)
            px[x, y] = (r, g, b, 255)

    # 2. Soft ambient brand halos (cyan top-left, violet bottom-right)
    glow = Image.new("RGBA", (SW, SH), (0, 0, 0, 0))
    gdraw = ImageDraw.Draw(glow)
    gdraw.ellipse([-90, -90, 290, 250], fill=(6, 182, 212, 34))
    gdraw.ellipse([SW - 300, SH - 220, SW + 110, SH + 120], fill=(124, 58, 237, 36))
    glow = glow.filter(ImageFilter.GaussianBlur(radius=48))
    base = Image.alpha_composite(base, glow)

    # 3. Top 3px brand gradient accent bar
    draw = ImageDraw.Draw(base)
    bar_h = 3 * SCALE
    c_cyan = (6, 182, 212)
    c_violet = (124, 58, 237)
    c_indigo = (79, 70, 229)
    for x in range(SW):
        tx = x / max(1, SW - 1)
        if tx < 0.55:
            col = lerp_color(c_cyan, c_violet, tx / 0.55)
        else:
            col = lerp_color(c_violet, c_indigo, (tx - 0.55) / 0.45)
        draw.line([(x, 0), (x, bar_h - 1)], fill=(*col, 255))

    # 4. Crisp 1px branded border + inner white highlight rim
    draw.rectangle([0, 0, SW - 1, SH - 1], outline=(199, 210, 254, 255), width=SCALE)
    draw.rectangle(
        [SCALE, bar_h, SW - 1 - SCALE, SH - 1 - SCALE],
        outline=(255, 255, 255, 190),
        width=SCALE,
    )

    # 5. Circular white emblem badge shadow + crisp white medallion on left
    cx, cy = 86 * SCALE, 92 * SCALE
    badge_r = 44 * SCALE

    shadow = Image.new("RGBA", (SW, SH), (0, 0, 0, 0))
    sdraw = ImageDraw.Draw(shadow)
    sdraw.ellipse(
        [cx - badge_r, cy - badge_r + 6 * SCALE, cx + badge_r, cy + badge_r + 6 * SCALE],
        fill=(79, 70, 229, 44),
    )
    shadow = shadow.filter(ImageFilter.GaussianBlur(radius=14 * SCALE))
    base = Image.alpha_composite(base, shadow)

    draw = ImageDraw.Draw(base)
    draw.ellipse(
        [cx - badge_r, cy - badge_r, cx + badge_r, cy + badge_r],
        fill=(255, 255, 255, 255),
        outline=(226, 232, 240, 255),
        width=SCALE,
    )

    # 6. Official inJaDesk icon centered crisply inside medallion
    logo = Image.open(LOGO_PATH).convert("RGBA")
    logo_size = 58 * SCALE
    logo = logo.resize((logo_size, logo_size), Image.Resampling.LANCZOS)
    base.alpha_composite(logo, (cx - logo_size // 2, cy - logo_size // 2))

    # 7. Typography (Right side: RTL Persian headline + English brand capsule + bilingual subtitle)
    font_bold = ImageFont.truetype(os.path.join(FONT_DIR, "Vazirmatn-Bold.ttf"), 23 * SCALE)
    font_pill = ImageFont.truetype(os.path.join(FONT_DIR, "Vazirmatn-Bold.ttf"), 12 * SCALE)
    font_sub = ImageFont.truetype(os.path.join(FONT_DIR, "Vazirmatn-SemiBold.ttf"), 13 * SCALE)
    font_meta = ImageFont.truetype(os.path.join(FONT_DIR, "Vazirmatn-Medium.ttf"), 11 * SCALE)

    content_left = 152 * SCALE
    content_right = (W - 26) * SCALE

    # Brand capsule pill on left of title row ("inJaDesk")
    pill_text = "inJaDesk"
    pb = draw.textbbox((0, 0), pill_text, font=font_pill)
    pw = (pb[2] - pb[0]) + 18 * SCALE
    ph = 24 * SCALE
    pill_x = content_left
    pill_y = 42 * SCALE
    draw.rounded_rectangle(
        [pill_x, pill_y, pill_x + pw, pill_y + ph],
        radius=12 * SCALE,
        fill=(237, 233, 254, 255),
        outline=(196, 181, 253, 255),
        width=SCALE,
    )
    draw.text(
        (pill_x + pw // 2, pill_y + ph // 2 - 1 * SCALE),
        pill_text,
        font=font_pill,
        fill=(109, 40, 217, 255),
        anchor="mm",
    )

    # Persian brand title anchored cleanly to right edge ("اینجادسک")
    fa_title = "اینجادسک"
    draw.text(
        (content_right, 53 * SCALE),
        fa_title,
        font=font_bold,
        fill=(15, 23, 42, 255),
        anchor="rm",
        direction="rtl",
        language="fa",
    )

    # Persian subtitle
    fa_sub = "در حال آماده‌سازی سریع برنامه..."
    draw.text(
        (content_right, 88 * SCALE),
        fa_sub,
        font=font_sub,
        fill=(71, 85, 105, 255),
        anchor="rm",
        direction="rtl",
        language="fa",
    )

    # English clean caption
    draw.text(
        (content_left, 113 * SCALE),
        "Preparing inJaDesk  •  v1.0",
        font=font_meta,
        fill=(100, 116, 139, 255),
        anchor="lm",
    )

    # Static recessed track for the animated progress bar
    track_x1 = content_left
    track_x2 = content_right
    track_y1 = 134 * SCALE
    track_y2 = 143 * SCALE
    draw.rounded_rectangle(
        [track_x1, track_y1, track_x2, track_y2],
        radius=5 * SCALE,
        fill=(226, 232, 240, 255),
    )

    return base


def render_frame(base: Image.Image, frame_idx: int) -> Image.Image:
    t = frame_idx / FRAMES
    img = base.copy()
    overlay = Image.new("RGBA", (SW, SH), (0, 0, 0, 0))
    odraw = ImageDraw.Draw(overlay)

    # 1. Rotating cyan -> violet luminous orbital arc around the circular logo
    cx, cy = 86 * SCALE, 92 * SCALE
    ring_r = 49 * SCALE
    start_deg = (t * 360.0) - 90.0
    segments = 36
    arc_span = 220.0
    c_cyan = (6, 182, 212)
    c_violet = (124, 58, 237)

    for s in range(segments):
        u0 = s / segments
        u1 = (s + 1.2) / segments
        a0 = start_deg + u0 * arc_span
        a1 = start_deg + u1 * arc_span
        col = lerp_color(c_cyan, c_violet, u0)
        alpha = int(255 * (u0 ** 1.35))
        odraw.arc(
            [cx - ring_r, cy - ring_r, cx + ring_r, cy + ring_r],
            start=a0,
            end=a1,
            fill=(*col, alpha),
            width=3 * SCALE,
        )

    # Bright leading comet dot on the orbital ring
    lead_rad = math.radians(start_deg + arc_span)
    dot_x = cx + ring_r * math.cos(lead_rad)
    dot_y = cy + ring_r * math.sin(lead_rad)
    dot_r = 3.6 * SCALE
    odraw.ellipse(
        [dot_x - dot_r, dot_y - dot_r, dot_x + dot_r, dot_y + dot_r],
        fill=(124, 58, 237, 255),
    )

    # 2. Smooth gliding liquid-gradient progress bar inside the recessed pill track
    track_x1 = 152 * SCALE
    track_x2 = (W - 26) * SCALE
    track_y1 = 134 * SCALE
    track_y2 = 143 * SCALE
    track_w = track_x2 - track_x1

    # Ease-in-out glide across full track (with seamless wrap)
    comet_w = int(track_w * 0.42)
    travel = track_w + comet_w
    comet_start = track_x1 - comet_w + int(travel * t)
    comet_end = comet_start + comet_w

    bar_layer = Image.new("RGBA", (SW, SH), (0, 0, 0, 0))
    bdraw = ImageDraw.Draw(bar_layer)
    clip_start = max(track_x1, comet_start)
    clip_end = min(track_x2, comet_end)
    if clip_end > clip_start:
        for x in range(clip_start, clip_end):
            u = (x - comet_start) / max(1, comet_w)
            col = lerp_color((6, 182, 212), (124, 58, 237), u)
            bdraw.line([(x, track_y1), (x, track_y2)], fill=(*col, 255))
        # Intersect rounded track mask with rounded comet capsule mask so both ends are always smooth pills
        track_mask = Image.new("L", (SW, SH), 0)
        ImageDraw.Draw(track_mask).rounded_rectangle(
            [track_x1, track_y1, track_x2, track_y2],
            radius=5 * SCALE,
            fill=255,
        )
        comet_mask = Image.new("L", (SW, SH), 0)
        ImageDraw.Draw(comet_mask).rounded_rectangle(
            [comet_start, track_y1, comet_end, track_y2],
            radius=5 * SCALE,
            fill=255,
        )
        combined_mask = Image.composite(comet_mask, Image.new("L", (SW, SH), 0), track_mask)
        bar_layer.putalpha(
            Image.composite(bar_layer.getchannel("A"), Image.new("L", (SW, SH), 0), combined_mask)
        )
        overlay = Image.alpha_composite(overlay, bar_layer)

    composed = Image.alpha_composite(img, overlay).convert("RGB")
    return composed.resize((W, H), Image.Resampling.LANCZOS)


def main():
    base = build_base_card()
    rgb_frames = [render_frame(base, i) for i in range(FRAMES)]
    rgb_frames[14].save(PREVIEW_PNG, format="PNG")

    # Quantize with FASTOCTREE + subtle dithering for silky smooth cyan-violet gradients
    pal_frames = [
        f.quantize(colors=256, method=Image.Quantize.FASTOCTREE, dither=Image.Dither.FLOYDSTEINBERG)
        for f in rgb_frames
    ]
    os.makedirs(os.path.dirname(OUT_GIF), exist_ok=True)
    pal_frames[0].save(
        OUT_GIF,
        save_all=True,
        append_images=pal_frames[1:],
        duration=DURATION_MS,
        loop=0,
        optimize=True,
    )
    print(f"Generated {OUT_GIF} ({os.path.getsize(OUT_GIF)} bytes, {W}x{H}, {FRAMES} frames)")


if __name__ == "__main__":
    main()
