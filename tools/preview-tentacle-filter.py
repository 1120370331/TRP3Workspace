#!/usr/bin/env python3
"""Approximate preview of the tentacle-filter overlay.

This re-implements the same geometry and layer colours as
``examples/tentacle-filter/src/filter.lua`` with Pillow/numpy, so the README can
show what the self-drawn filter is going for. It is a stylised mock-up, not an
in-game screenshot: the real client uses WoW's own gradient quads and blend
modes, and the backdrop below is only a stand-in scene.
"""
from __future__ import annotations

import argparse
import math
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw, ImageFilter, ImageFont

# Same normalized control points as SHAPES in src/filter.lua (x right, y up).
SHAPES = [
    (-1.25, -0.10, -0.70, 0.55, -0.30, 0.70, 0.20, 0.32),
    (0.35, 1.30, 0.72, 0.66, 0.52, 0.10, 0.04, -0.30),
    (1.25, 0.10, 0.75, -0.45, 0.40, -0.62, -0.10, -0.36),
    (-0.25, -1.30, -0.56, -0.66, -0.30, -0.22, 0.12, 0.06),
    (-1.20, -0.75, -0.65, -0.30, -0.10, 0.28, 0.30, 0.05),
    (1.20, 0.75, 0.60, 0.30, 0.15, -0.25, -0.24, -0.10),
]
SHAPE_PLAN = {2: [1, 3], 3: [1, 2, 3], 4: [1, 2, 3, 4], 5: [1, 2, 3, 4, 5], 6: [1, 2, 3, 4, 5, 6]}
LAYER_WIDTH = {"body": 2.0, "mid": 1.30, "core": 0.60, "vein": 0.16}
LAYER_BLUR = {"body": 7, "mid": 5, "core": 4, "vein": 3}


def bezier(shape, t):
    x0, y0, x1, y1, x2, y2, x3, y3 = shape
    u = 1 - t
    a, b, c, d = u * u * u, 3 * u * u * t, 3 * u * t * t, t * t * t
    return a * x0 + b * x1 + c * x2 + d * x3, a * y0 + b * y1 + c * y2 + d * y3


def radius_at(base, t, phase, intensity):
    taper = 0.10 + 0.90 * (1 - t) ** 0.70
    return base * taper * (0.96 + 0.04 * math.sin(t * 3.1 + phase)) * (0.90 + 0.10 * intensity)


def spine_points(shape, width, height, samples):
    points = []
    for index in range(samples):
        t = index / (samples - 1)
        nx, ny = bezier(shape, t)
        points.append((width * 0.5 + nx * width * 0.5, height * 0.5 - ny * height * 0.5, t))
    return points


def add_segment(draw, p0, p1, width):
    x0, y0 = p0
    x1, y1 = p1
    dx, dy = x1 - x0, y1 - y0
    length = math.hypot(dx, dy) or 1.0
    nx, ny = -dy / length, dx / length
    half = width * 0.5
    # Overlap along the path (masks are unioned) so bends do not leave wedges.
    ex, ey = dx / length * length * 0.45, dy / length * length * 0.45
    draw.polygon(
        [
            (x0 - ex + nx * half, y0 - ey + ny * half),
            (x1 + ex + nx * half, y1 + ey + ny * half),
            (x1 + ex - nx * half, y1 + ey - ny * half),
            (x0 - ex - nx * half, y0 - ey - ny * half),
        ],
        fill=255,
    )


def add_blotch(draw, centre, width, height, angle):
    cos_a, sin_a = math.cos(angle), math.sin(angle)
    points = []
    for step in range(24):
        theta = step / 24 * math.pi * 2
        x, y = math.cos(theta) * width * 0.5, math.sin(theta) * height * 0.5
        points.append((centre[0] + x * cos_a - y * sin_a, centre[1] + x * sin_a + y * cos_a))
    draw.polygon(points, fill=255)


def star_mask(size, centre, radius):
    yy, xx = np.mgrid[0:size[1], 0:size[0]]
    distance = np.hypot(xx - centre[0], yy - centre[1]) / max(radius, 1e-3)
    return np.clip(1.0 - distance, 0.0, 1.0) ** 2.2


def render(backdrop: Path | None, width: int, height: int, intensity: int, count: int, masks_out: Path | None = None) -> Image.Image:
    if backdrop and backdrop.exists():
        base = Image.open(backdrop).convert("RGB").resize((width, height), Image.LANCZOS)
        # Heavy blur + dim: the stand-in scene should read as "some night scene"
        # without its own tentacles competing with the drawn overlay.
        base = base.filter(ImageFilter.GaussianBlur(22))
        base = Image.blend(base, base.convert("L").convert("RGB"), 0.45)
        canvas = np.asarray(base, dtype=np.float32) * 0.55
    else:
        yy, xx = np.mgrid[0:height, 0:width]
        depth = (yy / height)[..., None]
        glow = np.exp(
            -(
                (xx - width * 0.5) ** 2 / (2 * (width * 0.35) ** 2)
                + (yy - height * 0.55) ** 2 / (2 * (height * 0.30) ** 2)
            )
        )[..., None]
        canvas = np.array([10, 12, 22], dtype=np.float32) * (1 - 0.30 * depth)
        canvas = canvas + glow * np.array([26, 18, 44], dtype=np.float32)
        canvas = np.clip(canvas, 0, 255)

    size = (width, height)
    plan = SHAPE_PLAN.get(count, SHAPE_PLAN[4])
    samples = 18 if intensity == 2 else (14 if intensity == 1 else 22)
    layers = {name: Image.new("L", size, 0) for name in LAYER_WIDTH}
    blotches = Image.new("L", size, 0)
    draws = {name: ImageDraw.Draw(image) for name, image in layers.items()}
    blotch_draw = ImageDraw.Draw(blotches)

    for order_index, shape_index in enumerate(plan):
        shape = SHAPES[shape_index - 1]
        phase = (order_index + 1) * 0.83
        points = spine_points(shape, width, height, samples)
        base = min(width, height) * (0.165 + 0.014 * intensity) * (0.86 + 0.07 * ((order_index + 1) % 3))
        radii = []
        for index in range(len(points) - 1):
            mid_t = (points[index][2] + points[index + 1][2]) * 0.5
            radius = radius_at(base, mid_t, phase, intensity)
            radii.append(radius)
            for name, width_scale in LAYER_WIDTH.items():
                if name == "mid" and intensity < 2:
                    continue
                if name == "vein" and intensity < 3:
                    continue
                add_segment(draws[name], points[index][:2], points[index + 1][:2], radius * width_scale)
        for mark in (0.20, 0.46, 0.72):
            index = max(1, min(len(points) - 2, int((samples - 1) * mark)))
            x0, y0, _ = points[index]
            x1, y1, _ = points[index + 1]
            angle = math.atan2(y1 - y0, x1 - x0) + math.pi * 0.5
            add_blotch(blotch_draw, (x0, y0), radii[index] * 1.50, radii[index] * 0.50, angle)

    masks = {
        name: np.asarray(image.filter(ImageFilter.GaussianBlur(LAYER_BLUR[name])), dtype=np.float32) / 255.0
        for name, image in layers.items()
    }
    blotch_mask = np.asarray(blotches.filter(ImageFilter.GaussianBlur(16)), dtype=np.float32) / 255.0
    if masks_out:
        masks_out.mkdir(parents=True, exist_ok=True)
        for name, image in layers.items():
            image.filter(ImageFilter.GaussianBlur(LAYER_BLUR[name])).save(masks_out / f'{name}.png')
        blotches.filter(ImageFilter.GaussianBlur(16)).save(masks_out / 'blotch.png')

    body_alpha = (masks["body"] * 0.68)[..., None]
    canvas = canvas * (1 - body_alpha) + np.array([66, 15, 127], dtype=np.float32) * body_alpha
    canvas += np.array([132, 38, 224], dtype=np.float32) * (masks["mid"] * 0.52)[..., None]
    canvas += np.array([229, 87, 255], dtype=np.float32) * (masks["core"] * 0.42)[..., None]
    canvas += np.array([255, 153, 255], dtype=np.float32) * (masks["vein"] * 0.30)[..., None]
    blotch_alpha = (blotch_mask * 0.32)[..., None]
    canvas = canvas * (1 - blotch_alpha) + np.array([3, 0, 7], dtype=np.float32) * blotch_alpha

    yy, xx = np.mgrid[0:height, 0:width]
    edge_x = np.minimum(xx, width - 1 - xx) / (width * 0.5)
    edge_y = np.minimum(yy, height - 1 - yy) / (height * 0.5)
    edge = np.clip(1 - np.minimum(edge_x, edge_y) / 0.42, 0, 1) ** 1.6
    canvas = canvas * (1 - 0.45 * edge[..., None]) + np.array([52, 6, 92], dtype=np.float32) * (0.12 * edge[..., None])
    canvas += np.array([8, 2, 16], dtype=np.float32)

    for index in range(8):
        angle = (index + 1) / 8 * math.pi * 2
        radius = min(width, height) * (0.30 + 0.06 * ((index + 1) % 3))
        centre = (width * 0.5 + math.cos(angle) * radius * 1.5, height * 0.5 + math.sin(angle) * radius)
        canvas += np.array([170, 70, 230], dtype=np.float32) * (star_mask(size, centre, 10 + (index * 7) % 14) * 0.55)[..., None]

    canvas = np.clip(canvas, 0, 255).astype(np.uint8)
    image = Image.fromarray(canvas)

    draw = ImageDraw.Draw(image, "RGBA")
    draw.rectangle([0, height - 34, width, height], fill=(8, 3, 16, 200))
    font = ImageFont.load_default()
    draw.text(
        (16, height - 24),
        "DRAWN FALLBACK PREVIEW - mock-up only; the default mode renders real client models",
        fill=(210, 190, 235, 255),
        font=font,
    )
    return image


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--backdrop", type=Path, default=None, help="optional stand-in scene image")
    parser.add_argument("--out", type=Path, default=Path("examples/tentacle-filter/preview.png"))
    parser.add_argument("--width", type=int, default=1920)
    parser.add_argument("--height", type=int, default=1080)
    parser.add_argument("--intensity", type=int, default=2, choices=[1, 2, 3])
    parser.add_argument("--count", type=int, default=4, choices=[2, 3, 4, 5, 6])
    parser.add_argument("--masks", type=Path, default=None, help="debug: write layer masks to this directory")
    args = parser.parse_args()
    image = render(args.backdrop, args.width, args.height, args.intensity, args.count, args.masks)
    args.out.parent.mkdir(parents=True, exist_ok=True)
    image.save(args.out)
    print(f"wrote {args.out} ({image.width}x{image.height})")


if __name__ == "__main__":
    main()
