#!/usr/bin/env python3
"""Generate every placeholder sprite in assets/sprites/.

Run from the project root:

    python3 tools/generate_placeholder_art.py

Nothing in the game depends on this script at runtime. It exists so the
placeholder art is reproducible and reviewable as code instead of arriving as a
pile of binary files nobody can diff. When real art is drawn, overwrite the PNGs
in place, keep the same filenames and the same pixel sizes, and delete this
script. No scene or script needs to change.

Only the Python standard library is used (zlib for PNG compression).
"""

import os
import random
import struct
import zlib

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
SPRITES = os.path.join(ROOT, "assets", "sprites")

# --------------------------------------------------------------------------
# Palette. Keep every sprite inside this list so the placeholder art at least
# reads as one game rather than a colour swatch explosion.
# --------------------------------------------------------------------------
PALETTE = {
    "void":        (0x0B, 0x0D, 0x1F, 255),
    "outline":     (0x10, 0x12, 0x28, 255),
    "hull_dark":   (0x2C, 0x3E, 0x66, 255),
    "hull_mid":    (0x4A, 0x6F, 0xA5, 255),
    "hull_light":  (0x8B, 0xE8, 0xF5, 255),
    "dome":        (0xD6, 0xF7, 0xFF, 255),
    "beam":        (0x8B, 0xE8, 0xF5, 255),
    "warn":        (0xFF, 0xD1, 0x66, 255),
    "danger":      (0xD9, 0x57, 0x63, 255),
    "chaser":      (0xEF, 0x47, 0x6F, 255),
    "drifter":     (0xA0, 0x6C, 0xD5, 255),
    "good":        (0x06, 0xD6, 0xA0, 255),
    "bone":        (0xF2, 0xF0, 0xE5, 255),
    "stone_light": (0x5A, 0x69, 0x88, 255),
    "stone_mid":   (0x3A, 0x44, 0x66, 255),
    "stone_dark":  (0x23, 0x28, 0x40, 255),
    "metal":       (0x7C, 0x84, 0x96, 255),
    "metal_light": (0xAA, 0xB2, 0xC4, 255),
    "clear":       (0, 0, 0, 0),
}


class Canvas:
    """A tiny RGBA pixel buffer that can save itself as a PNG."""

    def __init__(self, width, height):
        self.w = width
        self.h = height
        self.px = [[(0, 0, 0, 0)] * width for _ in range(height)]

    def set(self, x, y, colour):
        x, y = int(x), int(y)
        if 0 <= x < self.w and 0 <= y < self.h and colour[3] > 0:
            self.px[y][x] = colour

    def rect(self, x0, y0, x1, y1, colour):
        """Filled rectangle, inclusive of x0/y0, exclusive of x1/y1."""
        for y in range(int(y0), int(y1)):
            for x in range(int(x0), int(x1)):
                self.set(x, y, colour)

    def ellipse(self, cx, cy, rx, ry, colour):
        for y in range(self.h):
            for x in range(self.w):
                dx = (x + 0.5 - cx) / rx
                dy = (y + 0.5 - cy) / ry
                if dx * dx + dy * dy <= 1.0:
                    self.set(x, y, colour)

    def triangle(self, p0, p1, p2, colour):
        xs = [p0[0], p1[0], p2[0]]
        ys = [p0[1], p1[1], p2[1]]
        for y in range(int(min(ys)), int(max(ys)) + 1):
            for x in range(int(min(xs)), int(max(xs)) + 1):
                if _inside_triangle(x + 0.5, y + 0.5, p0, p1, p2):
                    self.set(x, y, colour)

    def outline(self, colour):
        """Put a 1px border on every opaque region. Cheap way to make flat
        placeholder shapes readable against a dark background."""
        result = [row[:] for row in self.px]
        for y in range(self.h):
            for x in range(self.w):
                if self.px[y][x][3] != 0:
                    continue
                touching = False
                for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1)):
                    nx, ny = x + dx, y + dy
                    if 0 <= nx < self.w and 0 <= ny < self.h and self.px[ny][nx][3] == 255:
                        touching = True
                        break
                if touching:
                    result[y][x] = colour
        self.px = result

    def blit(self, other, ox, oy):
        for y in range(other.h):
            for x in range(other.w):
                self.set(ox + x, oy + y, other.px[y][x])

    def scaled(self, factor):
        out = Canvas(self.w * factor, self.h * factor)
        for y in range(self.h):
            for x in range(self.w):
                out.rect(x * factor, y * factor, (x + 1) * factor, (y + 1) * factor, self.px[y][x])
        return out

    def save(self, relative_path):
        path = os.path.join(SPRITES, relative_path)
        os.makedirs(os.path.dirname(path), exist_ok=True)
        raw = bytearray()
        for row in self.px:
            raw.append(0)  # PNG filter type 0 (None) for each scanline
            for r, g, b, a in row:
                raw += bytes((r, g, b, a))
        header = struct.pack(">IIBBBBB", self.w, self.h, 8, 6, 0, 0, 0)
        blob = b"\x89PNG\r\n\x1a\n"
        blob += _chunk(b"IHDR", header)
        blob += _chunk(b"IDAT", zlib.compress(bytes(raw), 9))
        blob += _chunk(b"IEND", b"")
        with open(path, "wb") as handle:
            handle.write(blob)
        print("  %-46s %dx%d" % (relative_path, self.w, self.h))


def _chunk(tag, data):
    return struct.pack(">I", len(data)) + tag + data + struct.pack(">I", zlib.crc32(tag + data) & 0xFFFFFFFF)


def _inside_triangle(px, py, a, b, c):
    def sign(p, q, r):
        return (p[0] - r[0]) * (q[1] - r[1]) - (q[0] - r[0]) * (p[1] - r[1])

    d1 = sign((px, py), a, b)
    d2 = sign((px, py), b, c)
    d3 = sign((px, py), c, a)
    has_neg = d1 < 0 or d2 < 0 or d3 < 0
    has_pos = d1 > 0 or d2 > 0 or d3 > 0
    return not (has_neg and has_pos)


def fade(colour, alpha):
    return (colour[0], colour[1], colour[2], int(alpha * 255))


# --------------------------------------------------------------------------
# The sprites themselves.
# --------------------------------------------------------------------------

def saucer():
    """24x12. The collision shape in player.tscn is a 20x6 capsule, deliberately
    smaller than the art: forgiving hitboxes are what make a fast game feel fair."""
    c = Canvas(24, 12)
    c.ellipse(12, 4.5, 5.5, 3.5, PALETTE["dome"])
    c.rect(0, 5, 24, 12, PALETTE["clear"])
    c.ellipse(12, 6.5, 11, 2.6, PALETTE["hull_light"])
    c.ellipse(12, 7.6, 9, 2.0, PALETTE["hull_dark"])
    for x in (5, 9, 12, 15, 19):
        c.set(x, 7, PALETTE["warn"])
    c.outline(PALETTE["outline"])
    return c


def beam():
    """32x40 tractor beam cone, drawn pointing down with the wide end at the
    bottom. Alpha fades out over the length so it does not look like a wedge of
    solid plastic. The Area2D that does the actual pulling is a separate
    CollisionPolygon2D and does not have to match this exactly."""
    c = Canvas(32, 40)
    for y in range(40):
        t = y / 39.0
        half = 3 + t * 12
        alpha = (1.0 - t) * 0.55 + 0.08
        for x in range(32):
            if abs(x + 0.5 - 16) <= half:
                edge = abs(x + 0.5 - 16) / half
                c.set(x, y, fade(PALETTE["beam"], alpha * (0.45 + 0.55 * edge)))
    return c


def trail():
    """4x4 dot for the speed particles behind the saucer."""
    c = Canvas(4, 4)
    c.ellipse(2, 2, 2, 2, fade(PALETTE["hull_light"], 0.85))
    c.set(1, 1, PALETTE["dome"])
    return c


def cow():
    """14x10. The collectible. Slightly wider than tall so it reads as a cow
    silhouette rather than a blob."""
    c = Canvas(14, 10)
    c.rect(1, 2, 11, 7, PALETTE["bone"])
    c.rect(9, 1, 13, 5, PALETTE["bone"])       # head
    c.rect(2, 7, 4, 10, PALETTE["hull_dark"])  # legs
    c.rect(7, 7, 9, 10, PALETTE["hull_dark"])
    c.rect(3, 3, 5, 5, PALETTE["danger"])      # spots
    c.rect(6, 4, 8, 6, PALETTE["danger"])
    c.set(11, 2, PALETTE["outline"])           # eye
    c.outline(PALETTE["outline"])
    return c


def boost():
    """12x12 speed pickup. A chevron, because it should read as "forward"."""
    c = Canvas(12, 12)
    c.triangle((1, 1), (1, 10), (7, 5.5), PALETTE["warn"])
    c.triangle((5, 1), (5, 10), (11, 5.5), PALETTE["warn"])
    c.outline(PALETTE["outline"])
    return c


def drifter():
    """16x16. Slow floating hazard. Round and purple: reads as passive."""
    c = Canvas(16, 16)
    c.ellipse(8, 8, 6.5, 6.5, PALETTE["drifter"])
    c.ellipse(8, 6.5, 4.5, 3.5, fade(PALETTE["dome"], 0.35))
    for x in range(2, 15, 3):
        c.set(x, 14, PALETTE["drifter"])
        c.set(x, 15, PALETTE["drifter"])
    c.rect(5, 7, 7, 9, PALETTE["outline"])
    c.rect(9, 7, 11, 9, PALETTE["outline"])
    c.outline(PALETTE["outline"])
    return c


def chaser():
    """16x16. Points right by default; chaser.gd rotates it toward the player.
    Angular and red: reads as aggressive."""
    c = Canvas(16, 16)
    c.triangle((1, 1), (1, 14), (15, 7.5), PALETTE["chaser"])
    c.triangle((3, 5), (3, 10), (10, 7.5), PALETTE["warn"])
    c.outline(PALETTE["outline"])
    return c


def goal():
    """16x32 end-of-level beacon."""
    c = Canvas(16, 32)
    c.rect(6, 6, 10, 32, PALETTE["metal"])
    c.rect(6, 6, 7, 32, PALETTE["metal_light"])
    c.ellipse(8, 6, 6, 6, PALETTE["good"])
    c.ellipse(8, 5, 3, 3, PALETTE["bone"])
    for y in range(10, 32, 4):
        c.rect(5, y, 11, y + 1, fade(PALETTE["good"], 0.5))
    c.outline(PALETTE["outline"])
    return c


def checkpoint():
    """10x24 respawn marker. checkpoint.gd tints it green once it is armed, so the
    art itself is deliberately neutral grey."""
    c = Canvas(10, 24)
    c.rect(1, 0, 3, 24, PALETTE["metal"])
    c.triangle((3, 1), (3, 9), (9, 5), PALETTE["metal_light"])
    c.outline(PALETTE["outline"])
    return c


def tileset():
    """A 4x2 atlas of 16x16 tiles = 64x32. The atlas coordinates are wired into
    assets/tilesets/terrain.tres and into tools/build_levels.py; if you change
    the layout you must change both.

      (0,0) solid rock      (1,0) rock with a lit top edge
      (2,0) metal block     (3,0) floor spikes
      (0,1) background deco (1,1) thin platform (top 6px solid)
      (2,1) ceiling spikes  (3,1) unused, left transparent
    """
    rng = random.Random(51)  # fixed seed: regenerating gives byte-identical output
    atlas = Canvas(64, 32)

    def speckle(tile, base, light, dark):
        tile.rect(0, 0, 16, 16, base)
        for _ in range(18):
            tile.set(rng.randrange(16), rng.randrange(16), dark)
        for _ in range(10):
            tile.set(rng.randrange(16), rng.randrange(16), light)

    solid = Canvas(16, 16)
    speckle(solid, PALETTE["stone_mid"], PALETTE["stone_light"], PALETTE["stone_dark"])
    atlas.blit(solid, 0, 0)

    top = Canvas(16, 16)
    speckle(top, PALETTE["stone_mid"], PALETTE["stone_light"], PALETTE["stone_dark"])
    top.rect(0, 0, 16, 3, PALETTE["stone_light"])
    top.rect(0, 3, 16, 4, PALETTE["stone_mid"])
    atlas.blit(top, 16, 0)

    metal = Canvas(16, 16)
    metal.rect(0, 0, 16, 16, PALETTE["metal"])
    metal.rect(0, 0, 16, 2, PALETTE["metal_light"])
    metal.rect(0, 14, 16, 16, PALETTE["stone_dark"])
    for x in (3, 12):
        for y in (4, 11):
            metal.rect(x, y, x + 2, y + 2, PALETTE["metal_light"])
    atlas.blit(metal, 32, 0)

    spikes = Canvas(16, 16)
    spikes.rect(0, 10, 16, 16, PALETTE["stone_dark"])
    for i in range(4):
        x = i * 4
        spikes.triangle((x, 12), (x + 4, 12), (x + 2, 1), PALETTE["danger"])
    atlas.blit(spikes, 48, 0)

    deco = Canvas(16, 16)
    deco.rect(0, 0, 16, 16, PALETTE["stone_dark"])
    for _ in range(12):
        deco.set(rng.randrange(16), rng.randrange(16), PALETTE["stone_mid"])
    atlas.blit(deco, 0, 16)

    platform = Canvas(16, 16)
    platform.rect(0, 0, 16, 6, PALETTE["metal"])
    platform.rect(0, 0, 16, 2, PALETTE["metal_light"])
    platform.rect(0, 5, 16, 6, PALETTE["stone_dark"])
    atlas.blit(platform, 16, 16)

    ceiling = Canvas(16, 16)
    ceiling.rect(0, 0, 16, 6, PALETTE["stone_dark"])
    for i in range(4):
        x = i * 4
        ceiling.triangle((x, 4), (x + 4, 4), (x + 2, 15), PALETTE["danger"])
    atlas.blit(ceiling, 32, 16)

    return atlas


def hud_icons():
    small_cow = Canvas(8, 8)
    small_cow.rect(0, 2, 6, 6, PALETTE["bone"])
    small_cow.rect(5, 1, 8, 4, PALETTE["bone"])
    small_cow.rect(1, 3, 3, 5, PALETTE["danger"])
    small_cow.outline(PALETTE["outline"])

    small_boost = Canvas(8, 8)
    small_boost.triangle((0, 0), (0, 7), (5, 3.5), PALETTE["warn"])
    small_boost.triangle((3, 0), (3, 7), (8, 3.5), PALETTE["warn"])
    small_boost.outline(PALETTE["outline"])
    return small_cow, small_boost


def icon():
    """128x128 project icon: the saucer at 4x on a dark square."""
    c = Canvas(128, 128)
    c.rect(0, 0, 128, 128, PALETTE["void"])
    rng = random.Random(7)
    for _ in range(70):
        c.set(rng.randrange(128), rng.randrange(128), fade(PALETTE["bone"], 0.5))
    c.blit(saucer().scaled(4), 16, 40)
    return c


def main():
    print("Writing placeholder sprites to assets/sprites/ ...")
    saucer().save(os.path.join("player", "saucer.png"))
    beam().save(os.path.join("player", "beam.png"))
    trail().save(os.path.join("player", "trail.png"))
    cow().save(os.path.join("pickups", "cow.png"))
    boost().save(os.path.join("pickups", "boost.png"))
    drifter().save(os.path.join("enemies", "drifter.png"))
    chaser().save(os.path.join("enemies", "chaser.png"))
    goal().save(os.path.join("tiles", "goal.png"))
    checkpoint().save(os.path.join("tiles", "checkpoint.png"))
    tileset().save(os.path.join("tiles", "terrain.png"))
    small_cow, small_boost = hud_icons()
    small_cow.save(os.path.join("ui", "icon_cow.png"))
    small_boost.save(os.path.join("ui", "icon_boost.png"))
    icon().save(os.path.join("ui", "icon.png"))
    print("Done. These are placeholders: overwrite them in place with real art.")


if __name__ == "__main__":
    main()
