#!/usr/bin/env python3
"""Generates the Fileshare launcher icons for Android and iOS.

Run from the repository root:  python3 tool/generate_icons.py
"""
import os

from PIL import Image, ImageDraw

SIZE = 1024
MINT = (61, 220, 151)
CYAN = (63, 201, 244)

ANDROID_SIZES = {
    "mipmap-mdpi": 48,
    "mipmap-hdpi": 72,
    "mipmap-xhdpi": 96,
    "mipmap-xxhdpi": 144,
    "mipmap-xxxhdpi": 192,
}

IOS_SIZES = {
    "Icon-App-20x20@1x.png": 20,
    "Icon-App-20x20@2x.png": 40,
    "Icon-App-20x20@3x.png": 60,
    "Icon-App-29x29@1x.png": 29,
    "Icon-App-29x29@2x.png": 58,
    "Icon-App-29x29@3x.png": 87,
    "Icon-App-40x40@1x.png": 40,
    "Icon-App-40x40@2x.png": 80,
    "Icon-App-40x40@3x.png": 120,
    "Icon-App-60x60@2x.png": 120,
    "Icon-App-60x60@3x.png": 180,
    "Icon-App-76x76@1x.png": 76,
    "Icon-App-76x76@2x.png": 152,
    "Icon-App-83.5x83.5@2x.png": 167,
    "Icon-App-1024x1024@1x.png": 1024,
}


def gradient(size):
    img = Image.new("RGB", (size, size))
    px = img.load()
    for y in range(size):
        for x in range(size):
            t = (x / size + y / size) / 2
            px[x, y] = (
                int(MINT[0] + (CYAN[0] - MINT[0]) * t),
                int(MINT[1] + (CYAN[1] - MINT[1]) * t),
                int(MINT[2] + (CYAN[2] - MINT[2]) * t),
            )
    return img


def arrow(draw, cx, cy, scale, to_right):
    shaft_w = 34 * scale
    shaft_l = 320 * scale
    head_w = 104 * scale
    head_l = 128 * scale
    left = cx - shaft_l / 2
    right = cx + shaft_l / 2
    if to_right:
        draw.rounded_rectangle(
            [left, cy - shaft_w / 2, right - head_l * 0.6, cy + shaft_w / 2],
            radius=shaft_w / 2,
            fill=(255, 255, 255, 255),
        )
        draw.polygon(
            [
                (right, cy),
                (right - head_l, cy - head_w / 2),
                (right - head_l, cy + head_w / 2),
            ],
            fill=(255, 255, 255, 255),
        )
    else:
        draw.rounded_rectangle(
            [left + head_l * 0.6, cy - shaft_w / 2, right, cy + shaft_w / 2],
            radius=shaft_w / 2,
            fill=(255, 255, 255, 255),
        )
        draw.polygon(
            [
                (left, cy),
                (left + head_l, cy - head_w / 2),
                (left + head_l, cy + head_w / 2),
            ],
            fill=(255, 255, 255, 255),
        )


def build_master():
    base = gradient(SIZE).convert("RGBA")
    layer = Image.new("RGBA", (SIZE, SIZE), (0, 0, 0, 0))
    draw = ImageDraw.Draw(layer)
    draw.ellipse([163, 163, SIZE - 163, SIZE - 163], fill=(7, 10, 15, 120))
    arrow(draw, SIZE / 2, SIZE * 0.395, 1.0, True)
    arrow(draw, SIZE / 2, SIZE * 0.615, 1.0, False)
    return Image.alpha_composite(base, layer)


def main():
    master = build_master()
    root = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))

    for folder, size in ANDROID_SIZES.items():
        target = os.path.join(root, "android", "app", "src", "main", "res", folder)
        os.makedirs(target, exist_ok=True)
        master.resize((size, size), Image.LANCZOS).save(
            os.path.join(target, "ic_launcher.png")
        )

    ios_dir = os.path.join(
        root, "ios", "Runner", "Assets.xcassets", "AppIcon.appiconset"
    )
    for name, size in IOS_SIZES.items():
        # Apple rejects app icons that carry an alpha channel.
        master.resize((size, size), Image.LANCZOS).convert("RGB").save(
            os.path.join(ios_dir, name)
        )

    master.resize((512, 512), Image.LANCZOS).save(
        os.path.join(root, "docs", "icon.png")
    )
    print("icons written")


if __name__ == "__main__":
    main()
