#!/usr/bin/env python3
# =============================================================================
# lib/wallpaper_gen.py — original Fluent style wallpaper generator
# =============================================================================
# Renders smooth, banding free abstract gradients in the spirit of the Windows
# 11 "Bloom" artwork. Everything here is generated procedurally, so the output
# is original work with no licensing restrictions.
#
# Usage: wallpaper_gen.py OUTPUT_DIR [MIN_WIDTH] [MIN_HEIGHT]
# =============================================================================

from __future__ import annotations

import os
import sys

try:
    from PIL import Image, ImageChops, ImageFilter
except ImportError:  # pragma: no cover - guarded by the caller
    sys.stderr.write("Pillow (python3-pil) is required\n")
    sys.exit(1)

# Each palette is (background top, background bottom, bloom colors...)
PALETTES = [
    {
        "name": "bloom-01",
        "top": (6, 16, 46),
        "bottom": (12, 46, 96),
        "blooms": [(0, 120, 212), (64, 196, 255), (140, 82, 255)],
    },
    {
        "name": "bloom-02",
        "top": (24, 10, 44),
        "bottom": (72, 26, 96),
        "blooms": [(168, 74, 230), (255, 105, 180), (96, 132, 255)],
    },
    {
        "name": "bloom-03",
        "top": (4, 32, 30),
        "bottom": (10, 74, 68),
        "blooms": [(38, 190, 160), (120, 224, 190), (0, 148, 176)],
    },
    {
        "name": "bloom-04",
        "top": (34, 16, 6),
        "bottom": (96, 44, 14),
        "blooms": [(240, 150, 60), (255, 200, 120), (214, 90, 60)],
    },
]


def vertical_gradient(size: tuple[int, int], top: tuple[int, int, int],
                      bottom: tuple[int, int, int]) -> Image.Image:
    """Build a smooth vertical gradient by upscaling a 1 x 256 strip."""
    strip = Image.new("RGB", (1, 256))
    pixels = strip.load()
    for y in range(256):
        ratio = y / 255.0
        pixels[0, y] = (
            round(top[0] + (bottom[0] - top[0]) * ratio),
            round(top[1] + (bottom[1] - top[1]) * ratio),
            round(top[2] + (bottom[2] - top[2]) * ratio),
        )
    return strip.resize(size, Image.Resampling.BICUBIC)


def radial_mask(size: int) -> Image.Image:
    """Soft circular falloff mask, bright in the middle."""
    mask = Image.radial_gradient("L").resize((size, size), Image.Resampling.BICUBIC)
    return ImageChops.invert(mask)


def add_bloom(canvas: Image.Image, color: tuple[int, int, int],
              center: tuple[int, int], radius: int, strength: float) -> None:
    """Screen a soft colored light onto the canvas."""
    diameter = radius * 2
    mask = radial_mask(diameter).point(lambda value: int(value * strength))
    layer = Image.new("RGB", (diameter, diameter), color)

    box = (center[0] - radius, center[1] - radius)
    region = canvas.crop((box[0], box[1], box[0] + diameter, box[1] + diameter))
    if region.size != (diameter, diameter):
        return
    blended = ImageChops.screen(region, ImageChops.multiply(
        layer, Image.merge("RGB", (mask, mask, mask))))
    canvas.paste(blended, box)


def dither(image: Image.Image, sigma: float = 2.2) -> Image.Image:
    """Add imperceptible noise so large gradients never show banding."""
    noise = Image.effect_noise(image.size, sigma).convert("L")
    noise_rgb = Image.merge("RGB", (noise, noise, noise))
    return ImageChops.add(image, noise_rgb, scale=1.0, offset=-int(sigma))


def render(palette: dict, width: int, height: int) -> Image.Image:
    canvas = vertical_gradient((width, height), palette["top"], palette["bottom"])

    positions = [
        (int(width * 0.50), int(height * 0.52), int(min(width, height) * 0.62), 1.00),
        (int(width * 0.30), int(height * 0.34), int(min(width, height) * 0.40), 0.70),
        (int(width * 0.72), int(height * 0.66), int(min(width, height) * 0.46), 0.62),
    ]

    for color, (cx, cy, radius, strength) in zip(palette["blooms"], positions):
        add_bloom(canvas, color, (cx, cy), radius, strength)

    canvas = canvas.filter(ImageFilter.GaussianBlur(radius=max(2, width // 640)))
    return dither(canvas)


def main() -> int:
    if len(sys.argv) < 2:
        sys.stderr.write("usage: wallpaper_gen.py OUTPUT_DIR [MIN_WIDTH] [MIN_HEIGHT]\n")
        return 2

    out_dir = sys.argv[1]
    min_width = int(sys.argv[2]) if len(sys.argv) > 2 else 1920
    min_height = int(sys.argv[3]) if len(sys.argv) > 3 else 1080

    # Render comfortably above the requested minimum so scaling stays crisp
    width = max(2560, min_width)
    height = max(1440, min_height)

    os.makedirs(out_dir, exist_ok=True)

    written = 0
    for palette in PALETTES:
        target = os.path.join(out_dir, f"mint-win11-{palette['name']}.jpg")
        try:
            image = render(palette, width, height)
            image.save(target, "JPEG", quality=94, optimize=True, progressive=True)
            print(target)
            written += 1
        except Exception as error:  # keep going, one failure is not fatal
            sys.stderr.write(f"failed to render {palette['name']}: {error}\n")

    return 0 if written else 1


if __name__ == "__main__":
    sys.exit(main())
