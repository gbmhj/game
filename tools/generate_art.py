#!/usr/bin/env python3
"""Double-Jump Trickery art builder.

Transforms the CC0 Kenney Pixel Platformer source sheets into the runtime
sprites used by the game, then adds original programmatic pixel art (trap
overlays, motion frames, scenery, flags and UI).  Re-run from the project
root with:  python tools/generate_art.py
"""

from __future__ import annotations

import math
import random
from pathlib import Path

from PIL import Image, ImageDraw, ImageEnhance, ImageFont, ImageOps


ROOT = Path(__file__).resolve().parents[1]
SOURCE = Path(__file__).resolve().parent / "sources" / "kenney_pixel-platformer"
ART = ROOT / "assets" / "art"
FONT_PATH = ROOT / "assets" / "fonts" / "PressStart2P-Regular.ttf"
CELL = 40

NAVY = (12, 20, 38, 255)
INK = (18, 32, 55, 255)
MINT = (160, 235, 190, 255)
CREAM = (255, 244, 213, 255)
AMBER = (255, 190, 84, 255)
ROSE = (255, 105, 128, 255)


def save(relative: str, image: Image.Image) -> None:
    destination = ART / relative
    destination.parent.mkdir(parents=True, exist_ok=True)
    image.save(destination, optimize=True)


def sheet(name: str) -> Image.Image:
    return Image.open(SOURCE / name).convert("RGBA")


def tile(index: int, size: int = CELL) -> Image.Image:
    image = sheet("tilemap_packed.png")
    x, y = (index % 20) * 18, (index // 20) * 18
    return image.crop((x, y, x + 18, y + 18)).resize(
        (size, size), Image.Resampling.NEAREST
    )


def pixel_font(size: int) -> ImageFont.FreeTypeFont:
    return ImageFont.truetype(str(FONT_PATH), size)


def fit_icon(image: Image.Image, box: int = 32) -> Image.Image:
    result = ImageOps.contain(image, (box, box), Image.Resampling.NEAREST)
    return result


# ---------------------------------------------------------------------------
# Tiles and original gameplay overlays
# ---------------------------------------------------------------------------


def build_tiles() -> None:
    ground = tile(0)
    fill = tile(4)
    save("tiles/tile_ground_top.png", ground)
    save("tiles/tile_soil_fill.png", fill)

    brick = tile(80)
    save("tiles/brick_detective.png", brick)

    # A ghosted, readable ? marker for the editor.  In play the sprite is
    # alpha-zero and is revealed by the InvisibleBrick trap.
    ghost = Image.blend(brick, Image.new("RGBA", brick.size, (92, 166, 187, 255)), 0.22)
    ghost.putalpha(215)
    pen = ImageDraw.Draw(ghost)
    mark_font = pixel_font(22)
    mark = "?"
    box = pen.textbbox((0, 0), mark, font=mark_font)
    mx = (CELL - (box[2] - box[0])) // 2 - box[0]
    my = (CELL - (box[3] - box[1])) // 2 - box[1]
    pen.text((mx, my), mark, font=mark_font, fill=NAVY, stroke_width=2, stroke_fill=CREAM)
    save("tiles/brick_detective_ghost.png", ghost)

    # Breakable floor: same silhouette as ordinary ground, warmed and cracked.
    warm = Image.new("RGBA", ground.size, (255, 183, 112, 36))
    breakable = Image.alpha_composite(ground, warm)
    pen = ImageDraw.Draw(breakable)
    cracks = [[(5, 5), (11, 10), (8, 15), (16, 19), (13, 25)],
              [(11, 10), (18, 9)], [(16, 19), (24, 18), (28, 23)],
              [(24, 18), (27, 13), (34, 12)], [(22, 31), (28, 28), (34, 31)]]
    for line in cracks:
        pen.line(line, fill=(56, 37, 45, 235), width=2)
        pen.line([(x - 1, y) for x, y in line], fill=(255, 220, 170, 180), width=1)
    save("tiles/breakable_floor.png", breakable)

    broken = ImageEnhance.Brightness(breakable).enhance(0.76)
    broken = ImageEnhance.Color(broken).enhance(1.2)
    pen = ImageDraw.Draw(broken)
    for line in [[(2, 2), (12, 7), (9, 17), (20, 24), (16, 32), (29, 37)],
                 [(20, 24), (28, 20), (38, 22)],
                 [(9, 17), (3, 22)], [(29, 37), (34, 31)]]:
        pen.line(line, fill=INK, width=2)
    save("tiles/breakable_floor_cracked.png", broken)

    # Moving wall: blue brick recoloured toward amber and edged as a hazard.
    wall = Image.blend(brick, Image.new("RGBA", brick.size, (255, 163, 77, 255)), 0.32)
    stripes = Image.new("RGBA", brick.size, (0, 0, 0, 0))
    pen = ImageDraw.Draw(stripes)
    for offset in range(-40, 80, 16):
        pen.polygon([(offset, 40), (offset + 7, 40), (offset + 27, 30),
                     (offset + 20, 30)], fill=(255, 197, 90, 255))
        pen.polygon([(offset, 6), (offset + 7, 6), (offset + 22, 0),
                     (offset + 15, 0)], fill=(255, 197, 90, 255))
    mask = Image.new("L", brick.size, 0)
    ImageDraw.Draw(mask).rectangle((3, 0, 36, 6), fill=255)
    ImageDraw.Draw(mask).rectangle((3, 31, 36, 38), fill=255)
    wall.alpha_composite(Image.composite(stripes, Image.new("RGBA", brick.size), mask))
    pen = ImageDraw.Draw(wall)
    pen.line([(2, 7), (37, 7)], fill=INK, width=2)
    pen.line([(2, 30), (37, 30)], fill=INK, width=2)
    save("tiles/moving_wall.png", wall)

    # One-way plank.  Collision is thinner than the art, like a real ledge.
    plank = Image.new("RGBA", (40, 16), (0, 0, 0, 0))
    p = ImageDraw.Draw(plank)
    p.rounded_rectangle((0, 0, 39, 11), radius=2, fill=NAVY)
    p.rectangle((2, 2, 37, 10), fill=(196, 128, 76, 255))
    p.line([(2, 2), (37, 2)], fill=(155, 231, 172, 255), width=2)
    p.line([(3, 4), (36, 4)], fill=(250, 208, 150, 255), width=1)
    p.line([(3, 7), (36, 7)], fill=(170, 104, 66, 255), width=1)
    p.line([(3, 10), (36, 10)], fill=(103, 66, 56, 255), width=1)
    for nx in (6, 33):
        p.rectangle((nx, 5, nx + 1, 8), fill=NAVY)
        p.point((nx, 5), fill=CREAM)
    save("tiles/platform_oneway.png", plank)

    # Spikes: four small front teeth plus highlights, bottom anchored.
    spikes = Image.new("RGBA", (40, 40), (0, 0, 0, 0))
    p = ImageDraw.Draw(spikes)
    for cx in (6, 19, 32):
        p.polygon([(cx - 8, 36), (cx, 7), (cx + 8, 36)], fill=NAVY)
        p.polygon([(cx - 5, 34), (cx, 13), (cx + 5, 34)], fill=(45, 153, 127, 255))
        p.polygon([(cx - 3, 34), (cx, 18), (cx + 1, 34)], fill=(135, 233, 178, 255))
        p.polygon([(cx, 18), (cx, 34), (cx + 2, 34)], fill=(234, 255, 222, 255))
        p.point((cx, 9), fill=(214, 255, 230, 255))
    p.rounded_rectangle((1, 33, 38, 39), radius=1, fill=NAVY)
    p.line([(2, 34), (37, 34)], fill=(108, 205, 165, 255), width=2)
    p.line([(3, 37), (36, 37)], fill=(49, 112, 117, 255), width=1)
    save("tiles/spike.png", spikes)

    ring = Image.new("RGBA", (64, 40), (0, 0, 0, 0))
    rp = ImageDraw.Draw(ring)
    rp.ellipse((3, 4, 60, 37), outline=(11, 23, 43, 255), width=8)
    rp.ellipse((3, 4, 60, 37), outline=(133, 238, 183, 255), width=5)
    rp.arc((5, 5, 58, 36), 188, 320, fill=(239, 255, 221, 255), width=2)
    for x, y in ((3, 14), (10, 3), (35, 3), (54, 5), (60, 23), (52, 35)):
        rp.rectangle((x, y, x + 1, y + 1), fill=CREAM)
    save("fx/jump_ring.png", ring)


# ---------------------------------------------------------------------------
# Oopi the detective – derived animation frames
# ---------------------------------------------------------------------------


def pose(raw: Image.Image, sx: float = 1.0, sy: float = 1.0,
         rotation: float = 0.0, nudge_x: int = 0) -> Image.Image:
    """Reframe one source cell as a stretched, leaning 24px pose."""
    frame = raw
    if sx != 1.0 or sy != 1.0:
        frame = frame.resize(
            (max(1, round(24 * sx)), max(1, round(24 * sy))),
            Image.Resampling.NEAREST,
        )
    if rotation:
        frame = frame.rotate(rotation, resample=Image.Resampling.NEAREST)
    bbox = frame.getbbox()
    content = frame.crop(bbox)
    base = Image.new("RGBA", (24, 24), (0, 0, 0, 0))
    px = max(0, min(24 - content.width, (24 - content.width) // 2 + nudge_x))
    base.alpha_composite(content, (px, 24 - content.height))
    return base.resize((36, 36), Image.Resampling.NEAREST)


def build_oopi() -> None:
    sheet_image = sheet("tilemap-characters_packed.png")
    raw = [
        sheet_image.crop(((i % 9) * 24, (i // 9) * 24,
                          (i % 9) * 24 + 24, (i // 9) * 24 + 24))
        for i in range(8)
    ]
    for index, frame in enumerate(raw):
        save(f"characters/oopi_idle_{index:02d}.png",
             frame.resize((36, 36), Image.Resampling.NEAREST))

    run_rot = [-4, -2, 2, 5, 7, 4, 0, -5]
    run_sx = [1.05, 1.02, 0.98, 0.97, 1.05, 1.02, 0.98, 0.97]
    run_sy = [0.97, 0.99, 1.03, 1.04, 0.97, 0.99, 1.03, 1.04]
    for index in range(8):
        save(f"characters/oopi_run_{index:02d}.png",
             pose(raw[index % 2], run_sx[index], run_sy[index], run_rot[index],
                  nudge_x=1))

    for index, (sx, sy, rot) in enumerate(((0.98, 1.13, -3), (0.95, 1.17, -6))):
        save(f"characters/oopi_jump_{index:02d}.png",
             pose(raw[index], sx, sy, rot))
    for index, (sx, sy, rot) in enumerate(((1.11, 0.93, 4), (1.13, 0.95, 1))):
        save(f"characters/oopi_fall_{index:02d}.png",
             pose(raw[index], sx, sy, rot))


# ---------------------------------------------------------------------------
# Goal flags and small UI sprites
# ---------------------------------------------------------------------------


def flag_frame(variant: int) -> Image.Image:
    """A tiny waving mint pennant, authored at 24x60 then doubled."""
    low = Image.new("RGBA", (24, 60), (0, 0, 0, 0))
    p = ImageDraw.Draw(low)
    p.rectangle((4, 10, 5, 59), fill=NAVY)
    p.line([(5, 11), (5, 58)], fill=(201, 242, 211, 255))
    p.line([(4, 11), (4, 58)], fill=(71, 130, 123, 255))
    p.ellipse((3, 4, 7, 9), fill=NAVY)
    p.ellipse((4, 5, 6, 8), fill=AMBER)
    p.point((4, 5), fill=CREAM)

    f = variant % 3
    if f == 0:
        pts = [(8, 11), (20, 12), (17, 18), (22, 24), (8, 25)]
    elif f == 1:
        pts = [(8, 12), (21, 11), (18, 17), (21, 25), (8, 24)]
    else:
        pts = [(8, 11), (19, 13), (17, 19), (23, 23), (8, 25)]
    p.polygon(pts, fill=NAVY)
    inner = [(x - 1 if x == max(a for a, _ in pts) else x + 1, y + (1 if i == 0 else 0))
             for i, (x, y) in enumerate(pts)]
    # Inset core: same silhouette, two pixels nearer the pole.
    core = [(10, 13), (18, 14 + f % 2), (16, 18), (20, 23), (10, 23)]
    p.polygon(core, fill=(102, 208, 162, 255))
    p.line([(11, 14), (17, 15 + f % 2)], fill=(192, 248, 204, 255), width=1)
    # Five-point pixel star.
    star = [(0, -2), (1, -1), (2, -1), (2, 0), (1, 0), (2, 2), (1, 2),
            (0, 3), (-1, 2), (-2, 2), (-1, 0), (-2, 0), (-2, -1), (-1, -1)]
    for dx, dy in star:
        x, y = 14 + dx, 18 + dy
        if 0 <= x < 24 and 0 <= y < 60:
            p.point((x, y), fill=CREAM)
    return low.resize((48, 120), Image.Resampling.NEAREST)


def build_ui() -> None:
    app_icon = Image.new("RGBA", (128, 128), NAVY)
    ip = ImageDraw.Draw(app_icon)
    ip.rounded_rectangle((3, 3, 124, 124), radius=22, outline=(123, 214, 177, 255), width=4)
    ip.rectangle((18, 18, 28, 20), fill=AMBER)
    oopi = Image.open(ART / "characters" / "oopi_idle_00.png").convert("RGBA")
    oopi = oopi.resize((108, 108), Image.Resampling.NEAREST)
    app_icon.alpha_composite(oopi, (10, 10))
    save("ui/app_icon.png", app_icon)

    for index in range(3):
        save(f"characters/flag_{index:02d}.png", flag_frame(index))

    alert = Image.new("RGBA", (16, 20), (0, 0, 0, 0))
    p = ImageDraw.Draw(alert)
    p.rounded_rectangle((0, 0, 15, 19), radius=3, fill=AMBER, outline=NAVY, width=1)
    p.rectangle((7, 3, 8, 11), fill=NAVY)
    p.rectangle((7, 14, 8, 16), fill=NAVY)
    save("ui/alert.png", alert.resize((32, 40), Image.Resampling.NEAREST))

    bar = Image.new("RGBA", (1280, 80), (0, 0, 0, 0))
    p = ImageDraw.Draw(bar)
    p.rectangle((0, 0, 1279, 79), fill=(8, 16, 34, 236))
    p.rectangle((0, 76, 1279, 79), fill=(52, 112, 123, 255))
    p.line([(0, 76), (1279, 76)], fill=(119, 209, 174, 255), width=1)
    for x in range(0, 42, 6):
        p.rectangle((x, 0, x + 2, 3), fill=(252, 193, 97, 255))
        p.rectangle((x, 5, x + 2, 7), fill=(102, 205, 164, 255))
    p.rectangle((0, 0, 1279, 1), fill=(20, 34, 58, 255))
    save("ui/hud_bar.png", bar)

    panel = Image.new("RGBA", (680, 330), (0, 0, 0, 0))
    p = ImageDraw.Draw(panel)
    p.rounded_rectangle((2, 2, 677, 327), radius=16, fill=NAVY, outline=(62, 118, 133, 255), width=4)
    p.rounded_rectangle((14, 14, 665, 315), radius=8, outline=(124, 216, 179, 255), width=2)
    p.rectangle((24, 16, 65, 19), fill=AMBER)
    p.rectangle((615, 16, 655, 19), fill=AMBER)
    for x, y in ((24, 22), (650, 22), (24, 305), (650, 305)):
        p.rectangle((x, y, x + 4, y + 4), fill=(246, 246, 211, 255))
    save("ui/clear_panel.png", panel)

    toast = Image.new("RGBA", (620, 52), (0, 0, 0, 0))
    p = ImageDraw.Draw(toast)
    p.rounded_rectangle((1, 1, 618, 50), radius=8, fill=(10, 25, 43, 238),
                        outline=(127, 215, 177, 255), width=2)
    p.rectangle((12, 13, 15, 38), fill=AMBER)
    save("ui/toast_panel.png", toast)

    empty = Image.new("RGBA", (32, 32), (0, 0, 0, 0))
    p = ImageDraw.Draw(empty)
    for offset in (5, 16, 27):
        for xy in ((offset, 4), (4, offset), (offset, 27), (27, offset)):
            p.rectangle((xy[0], xy[1], xy[0] + 1, xy[1] + 1), fill=(222, 233, 215, 220))
    save("ui/brush_00_empty.png", empty)

    # Logical keys 1..9,0 map to these ten tools:
    #   1=empty 2=ground 3=one-way 4=fixed spike 5=P 6=G
    #   7=S 8=hidden brick 9=breakable floor 0=moving wall
    # brush_00_empty is reserved for the 1 slot.
    brush_sources = [
        "tiles/tile_ground_top.png",            # brush_01: #
        "tiles/platform_oneway.png",             # brush_02: =
        "tiles/spike.png",                       # brush_03: ^
        "characters/oopi_idle_00.png",           # brush_04: P
        "characters/flag_01.png",                # brush_05: G
        "tiles/spike.png",                       # brush_06: S (with up arrow)
        "tiles/brick_detective_ghost.png",       # brush_07: ?
        "tiles/breakable_floor_cracked.png",     # brush_08: B
        "tiles/moving_wall.png",                 # brush_09: M
    ]
    for index, source in enumerate(brush_sources, start=1):
        icon = fit_icon(Image.open(ART / source).convert("RGBA"))
        canvas = Image.new("RGBA", (32, 32), (0, 0, 0, 0))
        canvas.alpha_composite(icon, ((32 - icon.width) // 2, (32 - icon.height) // 2))
        if index == 6:
            # Rising spike brush: add an up arrow so it reads separately from ^.
            p = ImageDraw.Draw(canvas)
            p.polygon([(26, 9), (20, 15), (24, 15), (24, 20), (28, 20),
                       (28, 15), (31, 15)], fill=AMBER)
        save(f"ui/brush_{index:02d}.png", canvas)


# ---------------------------------------------------------------------------
# Original layered pixel-art skies
# ---------------------------------------------------------------------------


BACKGROUNDS = {
    1: dict(
        sky=[(9, 16, 40), (20, 29, 63), (43, 46, 92), (82, 69, 112)],
        stars=["#f6edcf", "#bfe8dd", "#ffd991"],
        moon=(255, 241, 198),
        moon_shadow=(222, 200, 147),
        far="#263963", far_dark="#121d3b", snow="#c7d6df",
        near="#112a3d", hill="#1c4254", leaf="#2a8377",
        accent="#f0b869", seed=11,
    ),
    2: dict(
        sky=[(28, 15, 44), (69, 27, 64), (125, 49, 80), (203, 101, 87)],
        stars=["#ffedc6", "#ffc5ae", "#cfc1f2"],
        moon=(255, 214, 143),
        moon_shadow=(224, 155, 101),
        far="#473052", far_dark="#211c39", snow="#f7be9f",
        near="#21162f", hill="#4c2c48", leaf="#9c4c58",
        accent="#ffbb6d", seed=29,
    ),
}


def banded_sky(colors: list[tuple[int, int, int]], width: int = 1600,
               height: int = 720) -> Image.Image:
    image = Image.new("RGB", (width, height))
    p = ImageDraw.Draw(image)
    bands = 48
    for band in range(bands):
        t = band / (bands - 1)
        scaled = t * (len(colors) - 1)
        i = min(len(colors) - 2, int(scaled))
        f = scaled - i
        a = tuple(round(colors[i][k] + (colors[i + 1][k] - colors[i][k]) * f) for k in range(3))
        y0 = round(band * height / bands)
        y1 = round((band + 1) * height / bands)
        p.rectangle((0, y0, width, y1), fill=a)
    return image.convert("RGBA")


def build_sky(theme: int, spec: dict) -> None:
    rng = random.Random(spec["seed"])
    width, height = 1600, 720
    image = banded_sky(spec["sky"], width, height)
    p = ImageDraw.Draw(image, "RGBA")
    for i in range(150):
        x, y = rng.randrange(width), rng.randrange(0, 430)
        colour = spec["stars"][i % len(spec["stars"])]
        rgb = tuple(int(colour[j:j + 2], 16) for j in (1, 3, 5))
        size = 1 if i % 9 else 2
        p.rectangle((x, y, x + size - 1, y + size - 1), fill=rgb + (rng.randrange(120, 240),))
        if i % 17 == 0:
            p.point((x - 2, y), fill=rgb + (140,))
            p.point((x + size + 1, y), fill=rgb + (140,))
            p.point((x, y - 2), fill=rgb + (140,))
            p.point((x, y + size + 1), fill=rgb + (140,))

    # A chunky hider moon with a soft dithered halo.
    mx, my = (1195, 176) if theme == 1 else (1170, 206)
    halo = (46, 61, 104) if theme == 1 else (115, 62, 92)
    for radius, alpha in ((112, 22), (98, 30), (84, 46)):
        p.ellipse((mx - radius, my - radius, mx + radius, my + radius), fill=halo + (alpha,))
    p.ellipse((mx - 62, my - 62, mx + 62, my + 62), fill=spec["moon"] + (255,))
    # Pixel notches soften the circle.
    for dx, dy, radius in ((-69, 0, 10), (68, -7, 8), (-49, 42, 9), (52, 38, 8)):
        p.ellipse((mx + dx - radius, my + dy - radius,
                   mx + dx + radius, my + dy + radius), fill=spec["moon"] + (255,))
    for dx, dy, rx, ry in ((-17, -28, 12, 8), (19, -3, 18, 11), (-9, 27, 17, 8),
                           (34, 26, 7, 5), (33, -34, 5, 4)):
        p.ellipse((mx + dx - rx, my + dy - ry, mx + dx + rx, my + dy + ry),
                  fill=spec["moon_shadow"] + (180,))
    p.rectangle((mx - 70, my - 2, mx - 63, my + 2), fill=spec["moon"] + (255,))

    # Low wispy cloud shelves, kept behind all gameplay layers.
    cloud = spec["sky"][2]
    for i in range(11):
        x, y = rng.randrange(-100, width - 100), rng.randrange(280, 450)
        w = rng.randrange(140, 330)
        for step in range(4):
            p.rounded_rectangle((x + step * 18, y + step * 7, x + w - step * 15, y + 11 + step * 7),
                                radius=4, fill=(min(255, cloud[0] + 27), cloud[1] + 29, cloud[2] + 34, 36))

    save(f"background/bg_sky_{theme}.png", image)


def ridge_points(rng: random.Random, base: float, low: float, high: float,
                 width: int = 1600) -> list[tuple[int, int]]:
    points = []
    x = 0
    while x <= width:
        points.append((x, round(base - rng.uniform(low, high))))
        x += rng.choice((24, 32, 40, 48))
    return points


def build_far(theme: int, spec: dict) -> None:
    rng = random.Random(spec["seed"] + 40)
    width, height = 1600, 720
    image = Image.new("RGBA", (width, height), (0, 0, 0, 0))
    p = ImageDraw.Draw(image)
    far = tuple(int(spec["far"][j:j + 2], 16) for j in (1, 3, 5))
    dark = tuple(int(spec["far_dark"][j:j + 2], 16) for j in (1, 3, 5))
    snow = tuple(int(spec["snow"][j:j + 2], 16) for j in (1, 3, 5))
    peaks = ridge_points(rng, 610, 140, 300)
    # Back range.
    poly = [(0, height)] + peaks + [(width, height)]
    p.polygon(poly, fill=far + (255,))
    # Jagged snow caps on the highest points.
    for i in range(1, len(peaks) - 1):
        px, py = peaks[i]
        if py < 405:
            lx, ly = peaks[i - 1]
            rx, ry = peaks[i + 1]
            depth = min(58, (ly - py) + 20, (ry - py) + 20)
            p.polygon([(px, py), (px - 13, py + depth), (px - 4, py + depth - 10),
                       (px + 1, py + depth), (px + 7, py + depth - 13),
                       (px + 14, py + depth)], fill=snow + (225,))
            p.line([(px, py + 1), (px + 1, py + 22)], fill=dark + (130,), width=1)
    # A lower, darker foreground ridge gives depth without covering play.
    peaks2 = ridge_points(rng, 636, 60, 140)
    p.polygon([(0, height)] + peaks2 + [(width, height)], fill=dark + (190,))
    save(f"background/bg_far_{theme}.png", image)


def draw_pine(p: ImageDraw.ImageDraw, x: int, base_y: int, height: int,
              body: tuple, leaf: tuple, accent: tuple, alpha: int = 255) -> None:
    p.rectangle((x - 2, base_y - height // 3, x + 2, base_y), fill=body + (alpha,))
    tiers = 3 if height < 100 else 4
    for tier in range(tiers):
        t = tier / max(1, tiers - 1)
        top = base_y - height + round(t * height * 0.54)
        bottom = base_y - height + round((t + 0.5) * height * 0.74)
        half = round((0.25 + t * 0.73) * height * 0.38)
        p.polygon([(x, top), (x - half, bottom), (x + half, bottom)], fill=body + (alpha,))
        if tier == 0:
            p.polygon([(x, top + 5), (x - half // 2, bottom - 6), (x, bottom - 9)],
                      fill=leaf + (alpha,))
        if tier == tiers - 1:
            p.line([(x - half // 2, bottom - 9), (x, top + 9)], fill=leaf + (alpha,), width=1)
            p.point((x + 2, top + 10), fill=accent + (int(alpha * 0.8),))


def build_near(theme: int, spec: dict) -> None:
    rng = random.Random(spec["seed"] + 80)
    width, height = 1600, 720
    image = Image.new("RGBA", (width, height), (0, 0, 0, 0))
    p = ImageDraw.Draw(image, "RGBA")
    near = tuple(int(spec["near"][j:j + 2], 16) for j in (1, 3, 5))
    hill = tuple(int(spec["hill"][j:j + 2], 16) for j in (1, 3, 5))
    leaf = tuple(int(spec["leaf"][j:j + 2], 16) for j in (1, 3, 5))
    accent = tuple(int(spec["accent"][j:j + 2], 16) for j in (1, 3, 5))
    # Low rolling ridge.
    pts = [(0, height)]
    for x in range(0, width + 20, 20):
        y = 602 + round(28 * math.sin(x / 160.0 + spec["seed"]) + 14 * math.sin(x / 53.0))
        pts.append((x, y))
    pts.append((width, height))
    p.polygon(pts, fill=hill + (235,))
    # Tree line, spaced with gaps so the far mountains peek through.
    x = rng.randrange(5, 44)
    while x < width + 20:
        h = rng.randrange(70, 165)
        base = 644 + rng.randrange(-8, 14)
        draw_pine(p, x, base, h, near, leaf, accent, alpha=242)
        if rng.random() < 0.26:
            # Little hanging lanterns: the "trust issue" amber dot.
            lantern_x = x + rng.randrange(-24, 16)
            p.rectangle((lantern_x, base - 22, lantern_x + 8, base - 21),
                        fill=(38, 47, 60, 255))
            p.point((lantern_x + 4, base - 20), fill=accent + (255,))
        x += rng.randrange(52, 118)
    # Dark grounded strip so the art meets the terrain without a hard cut.
    p.rectangle((0, 672, width, height), fill=near + (255,))
    for i in range(32):
        x = rng.randrange(width)
        y = rng.randrange(674, 708)
        w = rng.randrange(3, 16)
        p.rectangle((x, y, x + w, y + 1), fill=hill + (200,))
        if i % 5 == 0:
            p.line([(x + 1, y - 14), (x, y)], fill=leaf + (210,), width=1)
            p.point((x + 1, y - 16), fill=accent + (230,))
    save(f"background/bg_near_{theme}.png", image)


def build_backgrounds() -> None:
    for theme, spec in BACKGROUNDS.items():
        build_sky(theme, spec)
        build_far(theme, spec)
        build_near(theme, spec)


def build_expansion_art() -> None:
    """Original pixel-art props for the stage expansion, plus Kenney enemy frames.

    The props use the same limited palette as the existing traps.  The three
    critters are recut, nearest-neighbour, from Kenney's original CC0
    ``tilemap-characters_packed.png`` sheet.  Keeping them on a 36px canvas
    makes their feet line up with ordinary floor cells.
    """
    def small(name: str, draw_fn) -> None:
        base = Image.new("RGBA", (20, 20), (0, 0, 0, 0))
        draw_fn(ImageDraw.Draw(base))
        save(f"tiles/{name}.png", base.resize((40, 40), Image.Resampling.NEAREST))

    def draw_ball(p: ImageDraw.ImageDraw) -> None:
        for a in range(0, 360, 45):
            rad = math.radians(a)
            tip = (10 + 9.6 * math.cos(rad), 10 + 9.6 * math.sin(rad))
            perp = (math.cos(rad + math.pi / 2), math.sin(rad + math.pi / 2))
            b1 = (10 + 5.0 * math.cos(rad) + 3.0 * perp[0],
                  10 + 5.0 * math.sin(rad) + 3.0 * perp[1])
            b2 = (10 + 5.0 * math.cos(rad) - 3.0 * perp[0],
                  10 + 5.0 * math.sin(rad) - 3.0 * perp[1])
            p.polygon([tip, b1, b2], fill=(224, 230, 238, 255))
            p.line([tip, b1], fill=NAVY, width=1)
        p.ellipse((2, 2, 17, 17), outline=NAVY, fill=(125, 147, 178, 255))
        p.ellipse((4, 4, 14, 14), fill=(49, 68, 103, 255))
        p.ellipse((6, 5, 9, 8), fill=(255, 225, 162, 255))
        p.ellipse((10, 11, 14, 15), fill=(30, 38, 66, 255))

    def draw_grow(p: ImageDraw.ImageDraw) -> None:
        p.polygon([(10, 1), (3, 19), (17, 19)], fill=INK)
        p.polygon([(10, 3), (5, 18), (15, 18)], fill=(234, 105, 142, 255))
        p.polygon([(10, 3), (10, 18), (15, 18)], fill=(159, 65, 107, 255))
        p.line([(10, 4), (9, 15)], fill=CREAM, width=1)
        p.rectangle((6, 17, 13, 19), fill=AMBER)

    def draw_pad(p: ImageDraw.ImageDraw) -> None:
        p.rounded_rectangle((1, 5, 18, 13), radius=3, fill=INK)
        p.rounded_rectangle((2, 3, 17, 10), radius=3, fill=(93, 227, 185, 255))
        p.line([(3, 6), (16, 6)], fill=CREAM, width=2)
        p.rectangle((4, 13, 15, 17), fill=(42, 100, 105, 255))
        p.line([(2, 17), (17, 17)], fill=INK, width=2)
        p.polygon([(10, 0), (7, 4), (13, 4)], fill=AMBER)

    def draw_press(p: ImageDraw.ImageDraw) -> None:
        p.rectangle((5, 0, 14, 4), fill=(113, 90, 126, 255))
        p.rectangle((8, 0, 11, 2), fill=AMBER)
        p.rounded_rectangle((2, 5, 17, 14), radius=2, fill=INK)
        p.rectangle((3, 6, 16, 12), fill=(192, 113, 134, 255))
        p.line([(4, 7), (15, 7)], fill=CREAM, width=1)
        for cx in (3, 7, 11, 15):
            p.polygon([(cx - 1, 14), (cx + 1, 14), (cx, 19)], fill=(255, 219, 161, 255))
        p.rectangle((2, 10, 17, 11), fill=(83, 52, 89, 255))

    def draw_switch_off(p: ImageDraw.ImageDraw) -> None:
        p.rounded_rectangle((3, 10, 16, 18), radius=2, fill=INK)
        p.rectangle((5, 12, 14, 17), fill=(167, 85, 98, 255))
        p.line([(10, 11), (15, 3)], fill=CREAM, width=2)
        p.ellipse((13, 1, 17, 5), fill=ROSE)
        p.rectangle((8, 7, 11, 11), fill=AMBER)

    def draw_switch_on(p: ImageDraw.ImageDraw) -> None:
        p.rounded_rectangle((3, 10, 16, 18), radius=2, fill=INK)
        p.rectangle((5, 12, 14, 17), fill=(70, 159, 139, 255))
        p.line([(10, 11), (5, 3)], fill=CREAM, width=2)
        p.ellipse((2, 1, 6, 5), fill=MINT)
        p.rectangle((8, 7, 11, 11), fill=AMBER)

    small("spike_ball", draw_ball)
    small("grow_spike", draw_grow)
    small("bounce_pad", draw_pad)
    small("drop_press", draw_press)
    small("wall_switch_off", draw_switch_off)
    small("wall_switch_on", draw_switch_on)

    beam = Image.new("RGBA", (40, 20), (0, 0, 0, 0))
    p = ImageDraw.Draw(beam)
    p.rectangle((0, 8, 39, 11), fill=(57, 196, 206, 220))
    p.line([(0, 9), (39, 9)], fill=(210, 255, 244, 255), width=2)
    p.rectangle((0, 13, 39, 15), fill=(43, 126, 160, 130))
    p.rectangle((18, 5, 21, 14), fill=AMBER)
    p.point((9, 6), fill=CREAM)
    p.point((31, 13), fill=CREAM)
    save("tiles/pulse_beam.png", beam)

    chars = sheet("tilemap-characters_packed.png")
    def enemy_frame(index: int, filename: str) -> None:
        cx, cy = (index % 9) * 24, (index // 9) * 24
        frame = chars.crop((cx, cy, cx + 24, cy + 24)).resize(
            (36, 36), Image.Resampling.NEAREST
        )
        save(f"characters/{filename}.png", frame)

    enemy_frame(13, "enemy_crawler_00")
    enemy_frame(14, "enemy_crawler_01")
    enemy_frame(11, "enemy_hopper_00")
    enemy_frame(12, "enemy_hopper_01")
    enemy_frame(15, "enemy_flyer_00")
    enemy_frame(16, "enemy_flyer_01")
    enemy_frame(17, "enemy_flyer_02")

    # A tiny star burst for a successful stomp.
    burst = Image.new("RGBA", (24, 24), (0, 0, 0, 0))
    p = ImageDraw.Draw(burst)
    p.polygon([(12, 1), (15, 9), (23, 12), (15, 15), (12, 23),
               (9, 15), (1, 12), (9, 9)], fill=AMBER)
    p.ellipse((9, 9, 15, 15), fill=CREAM)
    save("fx/stomp_star.png", burst)

    # Twelve extra tool icons: two rows of five plus P/G share the original
    # oopi/flag art through the host brush table.  The new ones follow the
    # exact brush_10..19 order used by the editor.
    new_brush_sources = [
        "tiles/spike_ball.png", "tiles/moving_wall.png", "tiles/wall_switch_off.png",
        "tiles/grow_spike.png", "tiles/bounce_pad.png", "tiles/drop_press.png",
        "tiles/pulse_beam.png", "characters/enemy_crawler_00.png",
        "characters/enemy_hopper_00.png", "characters/enemy_flyer_00.png",
    ]
    for index, source in enumerate(new_brush_sources, start=10):
        icon = fit_icon(Image.open(ART / source).convert("RGBA"))
        canvas = Image.new("RGBA", (32, 32), (0, 0, 0, 0))
        canvas.alpha_composite(icon, ((32 - icon.width) // 2, (32 - icon.height) // 2))
        save(f"ui/brush_{index:02d}.png", canvas)

    # Third-page brushes: upside-down spikes hanging from a brick underside.
    # The runtime textures are flipped vertically there; the dock needs its
    # own flipped thumbnail so the editor shows which way the teeth point.
    for index, source in ((20, "tiles/spike.png"), (21, "tiles/grow_spike.png")):
        inverted_source = ImageOps.flip(Image.open(ART / source).convert("RGBA"))
        icon = fit_icon(inverted_source)
        canvas = Image.new("RGBA", (32, 32), (0, 0, 0, 0))
        canvas.alpha_composite(icon, ((32 - icon.width) // 2, (32 - icon.height) // 2))
        save(f"ui/brush_{index:02d}.png", canvas)

    # Title illustration: an original moonlit theatre stage with curtains,
    # marquee bulbs and a little city skyline.  No third-party art is mixed in.
    width, height = 1280, 720
    title = banded_sky([(8, 11, 32), (24, 24, 66), (66, 35, 92), (148, 62, 103)], width, height)
    p = ImageDraw.Draw(title, "RGBA")
    rng = random.Random(402)
    for i in range(170):
        x, y = rng.randrange(width), rng.randrange(0, 390)
        colour = (255, 241, 198, rng.randrange(80, 220))
        p.rectangle((x, y, x + (1 if i % 11 else 2), y + (1 if i % 17 else 2)), fill=colour)
    for radius, alpha in ((105, 18), (84, 27), (63, 38)):
        p.ellipse((1004 - radius, 173 - radius, 1004 + radius, 173 + radius),
                  fill=(255, 196, 133, alpha))
    p.ellipse((950, 119, 1058, 227), fill=(255, 231, 178, 255))
    p.ellipse((974, 142, 1034, 202), fill=(245, 187, 128, 255))
    p.ellipse((985, 150, 1008, 172), fill=(255, 231, 178, 255))

    # Hanging marquee cables and warm bulbs.
    p.arc((-150, -280, 500, 260), 20, 110, fill=(255, 204, 117, 230), width=3)
    p.arc((780, -280, 1430, 260), 70, 160, fill=(255, 204, 117, 230), width=3)
    for x in range(75, 1200, 64):
        y = 46 + int(12 * math.sin(x * 0.012))
        p.ellipse((x - 11, y - 11, x + 11, y + 11), fill=(255, 203, 112, 45))
        p.ellipse((x - 5, y - 5, x + 5, y + 5), fill=(255, 223, 164, 255))

    # Theatrical velvet curtains on both sides, with pixel-pleat shading.
    for side in (0, 1):
        xs = range(0, 170) if side == 0 else range(width - 170, width)
        for x in xs:
            edge = abs((x - (0 if side == 0 else width - 1)))
            pleat = int(18 * math.sin(x * 0.17) + 10 * math.sin(x * 0.055))
            r = max(50, 124 + pleat - edge // 5)
            g = max(19, 36 + pleat // 3)
            b = max(48, 70 + pleat // 2)
            p.line([(x, 0), (x, 681 - edge // 3)], fill=(r, g, b, 235))
        tie_x = 17 if side == 0 else width - 17
        p.ellipse((tie_x - 14, 385, tie_x + 14, 420), fill=(255, 196, 100, 255))
        p.rectangle((tie_x - 4, 396, tie_x + 4, 440), fill=(228, 149, 70, 255))
    p.rectangle((0, 0, width, 10), fill=(42, 20, 52, 255))
    p.rectangle((0, 38, width, 42), fill=(255, 197, 110, 130))

    # Roof and distant skyline silhouettes below the menu.
    for i in range(24):
        bx = i * 58 - 20
        bh = rng.randrange(80, 210)
        p.rectangle((bx, 720 - bh, bx + rng.randrange(34, 54), 720),
                    fill=(17, 24, 52, 220))
        for wy in range(720 - bh + 16, 700, 28):
            if rng.random() < 0.42:
                p.rectangle((bx + 10, wy, bx + 15, wy + 7), fill=(255, 190, 104, 180))
    for i in range(0, 1280, 40):
        top = 664 + int(9 * math.sin(i * 0.045))
        p.rectangle((i, top, i + 39, 719), fill=(14, 25, 42, 255))
        p.line([(i, top), (i + 39, top)], fill=(41, 100, 104, 255), width=3)
        if (i // 40) % 4 == 1:
            p.rectangle((i + 15, top - 15, i + 23, top), fill=(255, 190, 84, 220))
    save("background/bg_title.png", title)


def main() -> None:
    # Required structure is explicit so a fresh checkout can regenerate.
    for folder in ("tiles", "characters", "ui", "fx", "background"):
        (ART / folder).mkdir(parents=True, exist_ok=True)
    build_tiles()
    build_oopi()
    build_ui()
    build_backgrounds()
    build_expansion_art()
    count = len(list(ART.rglob("*.png")))
    print(f"Double-Jump Trickery art generated: {count} PNG files in {ART}")


if __name__ == "__main__":
    main()
