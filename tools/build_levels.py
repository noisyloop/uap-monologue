#!/usr/bin/env python3
"""Turn the ASCII maps at the bottom of this file into Godot level scenes.

Run from the project root:

    python3 tools/build_levels.py

It writes:
    levels/level_XX.tscn            an inherited scene whose base is src/level/level.tscn
    resources/level_data/*.tres     one LevelData per level
    resources/level_list.tres       the campaign, in play order

Why a generator instead of hand-placed nodes? Because a level is 2000-odd tiles
and a TileMapLayer stores them as a packed byte array, which is not something a
human edits in a text file. Editing the ASCII map here is far easier to review in
a diff than editing the binary.

This is a one-way tool. Once you start moving things around in the Godot editor,
the .tscn files are the truth and re-running this would throw your edits away. At
that point either keep editing in Godot and stop using this, or make the change
here and regenerate. Do not do both.

Standard library only.
"""

import os
import struct

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))

# --------------------------------------------------------------------------
# Atlas coordinates, matching assets/tilesets/terrain.tres. If you rearrange the
# atlas you must change both files.
# --------------------------------------------------------------------------
TILE_SOLID = (0, 0)
TILE_TOP = (1, 0)
TILE_METAL = (2, 0)
TILE_SPIKE = (3, 0)
TILE_DECO = (0, 1)
TILE_PLATFORM = (1, 1)
TILE_CEILING_SPIKE = (2, 1)

TILE_PIXELS = 16
SOURCE_ID = 0

# Map characters that become terrain tiles.
TERRAIN_CHARS = "#M=^v"
# Map characters that are lethal, and which tile they draw.
HAZARD_TILES = {"^": TILE_SPIKE, "v": TILE_CEILING_SPIKE}

# Scenes instanced for the sparse "marks" entries.
ENTITY_SCENES = {
    "C": ("Cow", "res://src/pickups/cow.tscn"),
    "B": ("Boost", "res://src/pickups/boost.tscn"),
    "K": ("Checkpoint", "res://src/level/checkpoint.tscn"),
    "G": ("Goal", "res://src/level/goal.tscn"),
    "D": ("Drifter", "res://src/enemies/drifter/drifter.tscn"),
    "V": ("Drifter", "res://src/enemies/drifter/drifter.tscn"),
    "X": ("Chaser", "res://src/enemies/chaser/chaser.tscn"),
}

# Marks whose node sits on the surface of the tile below it rather than in the
# middle of its own tile: anything that visually stands on the ground.
GROUNDED_MARKS = {"G", "K"}


def encode_tile_map_data(cells):
    """cells: {(x, y): (atlas_x, atlas_y)} -> the PackedByteArray TileMapLayer wants.

    Layout, verified against Godot 4.4: a uint16 format header of 0, then twelve
    bytes per cell, all little-endian uint16:
    x, y, source id, atlas x, atlas y, alternative tile.
    """
    blob = struct.pack("<H", 0)
    for (x, y) in sorted(cells):
        atlas_x, atlas_y = cells[(x, y)]
        blob += struct.pack("<HHHHHH", x, y, SOURCE_ID, atlas_x, atlas_y, 0)
    return blob


def packed_byte_array(blob):
    return "PackedByteArray(%s)" % ", ".join(str(b) for b in blob)


def build_grid(level):
    """Expand a level definition into a width x height character grid.

    Order matters and is deliberately simple to follow:
      1. every row is filled with its pad character (default '.')
      2. if the level has a border, the outer columns become solid
      3. authored rows are painted over the top, so a row can punch a hole in
         anything above it
    """
    width, height = level["width"], level["height"]
    pad = level.get("pad", {})
    grid = []
    for y in range(height):
        grid.append([pad.get(y, ".")] * width)
    if level.get("border", True):
        for y in range(height):
            grid[y][0] = "#"
            grid[y][width - 1] = "#"
    for y, row in level.get("rows", {}).items():
        for x, char in enumerate(row[:width]):
            grid[y][x] = char
    return grid


def grid_to_cells(grid):
    """Split the grid into the two tile layers plus the list of hazard rectangles."""
    height, width = len(grid), len(grid[0])
    terrain = {}
    decor = {}
    for y in range(height):
        for x in range(width):
            char = grid[y][x]
            if char == "#":
                # A rock tile with nothing solid above it gets the lit top edge.
                above_solid = y > 0 and grid[y - 1][x] in "#M"
                terrain[(x, y)] = TILE_SOLID if above_solid else TILE_TOP
            elif char == "M":
                terrain[(x, y)] = TILE_METAL
            elif char == "=":
                terrain[(x, y)] = TILE_PLATFORM
            elif char in HAZARD_TILES:
                terrain[(x, y)] = HAZARD_TILES[char]
            elif char == ":":
                decor[(x, y)] = TILE_DECO
    return terrain, decor


def hazard_rects(grid):
    """Merge each horizontal run of spikes into one kill zone.

    One Area2D per run instead of one per tile: fewer nodes, and the physics
    server has fewer shapes to test every frame.
    """
    rects = []
    for y, row in enumerate(grid):
        x = 0
        while x < len(row):
            if row[x] not in HAZARD_TILES:
                x += 1
                continue
            start = x
            while x < len(row) and row[x] == row[start]:
                x += 1
            run = x - start
            centre_x = (start + run / 2.0) * TILE_PIXELS
            # Floor spikes point up out of the bottom of the tile, ceiling spikes
            # hang down from the top, so the lethal band sits differently.
            centre_y = y * TILE_PIXELS + (9 if row[start] == "^" else 10)
            rects.append((centre_x, centre_y, run * TILE_PIXELS - 2, 12))
    return rects


def mark_position(char, x, y):
    """Pixel position for an entity placed on tile (x, y)."""
    if char in GROUNDED_MARKS:
        # Sits on top of the tile below, which is where its sprite's feet are.
        return (x * TILE_PIXELS + TILE_PIXELS / 2.0, (y + 1) * TILE_PIXELS)
    if char == "C":
        # A cow's origin is its middle, and it should rest on the ground below.
        return (x * TILE_PIXELS + TILE_PIXELS / 2.0, (y + 1) * TILE_PIXELS - 5)
    return (x * TILE_PIXELS + TILE_PIXELS / 2.0, y * TILE_PIXELS + TILE_PIXELS / 2.0)


def vector2(pair):
    return "Vector2(%g, %g)" % pair


def build_scene(level):
    grid = build_grid(level)
    terrain, decor = grid_to_cells(grid)
    width_px = level["width"] * TILE_PIXELS
    height_px = level["height"] * TILE_PIXELS

    resources = [
        ('PackedScene', 'res://src/level/level.tscn', '1_base'),
        ('Resource', 'res://resources/level_data/%s.tres' % level["id"], '2_data'),
        ('PackedScene', 'res://src/level/kill_zone.tscn', '3_kill'),
    ]
    used_scenes = {}
    next_id = 4
    for char in level.get("marks", {}):
        if char == "P":  # the spawn marker already exists in the base scene
            continue
        name, path = ENTITY_SCENES[char]
        if path not in used_scenes:
            used_scenes[path] = "%d_%s" % (next_id, name.lower())
            resources.append(('PackedScene', path, used_scenes[path]))
            next_id += 1

    lines = ["[gd_scene load_steps=%d format=3]" % (len(resources) + 1), ""]
    for kind, path, ident in resources:
        lines.append('[ext_resource type="%s" path="%s" id="%s"]' % (kind, path, ident))
    lines.append("")

    # An inherited scene: the root is an instance of level.tscn, so every change
    # made to the base scene shows up in all eight levels.
    lines.append('[node name="Level" instance=ExtResource("1_base")]')
    lines.append('level_data = ExtResource("2_data")')
    lines.append("")
    lines.append('[node name="Decor" parent="." index="0"]')
    lines.append("tile_map_data = %s" % packed_byte_array(encode_tile_map_data(decor)))
    lines.append("")
    lines.append('[node name="Terrain" parent="." index="1"]')
    lines.append("tile_map_data = %s" % packed_byte_array(encode_tile_map_data(terrain)))
    lines.append("")

    spawn = level["marks"]["P"][0]
    lines.append('[node name="PlayerSpawn" parent="." index="3"]')
    lines.append("position = %s" % vector2(mark_position("P", *spawn)))
    lines.append("")

    # Out of bounds. Wider and deeper than the level so there is no way around it.
    lines.append('[node name="OutOfBounds" parent="Entities" instance=ExtResource("3_kill")]')
    lines.append("position = %s" % vector2((width_px / 2.0, height_px + 48)))
    lines.append("size = %s" % vector2((width_px + 512, 96)))
    lines.append("")

    for index, (cx, cy, w, h) in enumerate(hazard_rects(grid)):
        lines.append('[node name="Spikes%d" parent="Entities" instance=ExtResource("3_kill")]' % index)
        lines.append("position = %s" % vector2((cx, cy)))
        lines.append("size = %s" % vector2((w, h)))
        lines.append("")

    counters = {}
    for char, positions in sorted(level["marks"].items()):
        if char == "P":
            continue
        name, path = ENTITY_SCENES[char]
        for (x, y) in positions:
            counters[name] = counters.get(name, 0) + 1
            node_name = "%s%d" % (name, counters[name])
            lines.append('[node name="%s" parent="Entities" instance=ExtResource("%s")]'
                         % (node_name, used_scenes[path]))
            lines.append("position = %s" % vector2(mark_position(char, x, y)))
            if char == "D":
                lines.append("travel = Vector2(64, 0)")
            elif char == "V":
                lines.append("travel = Vector2(0, -64)")
            lines.append("")

    return "\n".join(lines).rstrip() + "\n"


def build_level_data(level, cow_total):
    return "\n".join([
        '[gd_resource type="Resource" script_class="LevelData" load_steps=2 format=3]',
        "",
        '[ext_resource type="Script" path="res://src/level/level_data.gd" id="1_script"]',
        "",
        "[resource]",
        'script = ExtResource("1_script")',
        'id = "%s"' % level["id"],
        'display_name = "%s"' % level["name"],
        'scene_path = "res://levels/%s.tscn"' % level["id"],
        'music_path = "res://assets/audio/music/%s.wav"' % level["id"],
        "cow_total = %d" % cow_total,
        "par_time = %.1f" % level["par"],
        "",
    ])


def build_level_list(levels):
    lines = [
        '[gd_resource type="Resource" script_class="LevelList" load_steps=%d format=3]' % (len(levels) + 3),
        "",
        '[ext_resource type="Script" path="res://src/level/level_data.gd" id="1_data_script"]',
    ]
    for index, level in enumerate(levels):
        lines.append('[ext_resource type="Resource" path="res://resources/level_data/%s.tres" id="%d_%s"]'
                     % (level["id"], index + 2, level["id"]))
    lines.append('[ext_resource type="Script" path="res://src/level/level_list.gd" id="%d_list_script"]'
                 % (len(levels) + 2))
    lines.append("")
    lines.append("[resource]")
    lines.append('script = ExtResource("%d_list_script")' % (len(levels) + 2))
    entries = ", ".join('ExtResource("%d_%s")' % (i + 2, lvl["id"]) for i, lvl in enumerate(levels))
    lines.append('levels = Array[ExtResource("1_data_script")]([%s])' % entries)
    lines.append("")
    return "\n".join(lines)


def check(level):
    """Fail loudly on the mistakes that are easy to make in an ASCII map."""
    grid = build_grid(level)
    marks = level["marks"]
    assert len(marks.get("P", [])) == 1, "%s: needs exactly one player spawn" % level["id"]
    assert len(marks.get("G", [])) == 1, "%s: needs exactly one goal" % level["id"]
    for char, positions in marks.items():
        for (x, y) in positions:
            assert 0 <= x < level["width"] and 0 <= y < level["height"], \
                "%s: mark %s at %d,%d is outside the map" % (level["id"], char, x, y)
            assert grid[y][x] not in TERRAIN_CHARS, \
                "%s: mark %s at %d,%d is buried inside a tile" % (level["id"], char, x, y)
            if char in GROUNDED_MARKS or char == "C":
                below = grid[y + 1][x] if y + 1 < level["height"] else "."
                assert below in "#M=", \
                    "%s: mark %s at %d,%d has no ground under it" % (level["id"], char, x, y)


def main():
    scenes_dir = os.path.join(ROOT, "levels")
    data_dir = os.path.join(ROOT, "resources", "level_data")
    os.makedirs(scenes_dir, exist_ok=True)
    os.makedirs(data_dir, exist_ok=True)

    for level in LEVELS:
        check(level)
        cow_total = len(level["marks"].get("C", []))
        with open(os.path.join(scenes_dir, "%s.tscn" % level["id"]), "w") as handle:
            handle.write(build_scene(level))
        with open(os.path.join(data_dir, "%s.tres" % level["id"]), "w") as handle:
            handle.write(build_level_data(level, cow_total))
        print("  %-12s %3dx%-3d  %2d cows  par %4.1fs" % (
            level["id"], level["width"], level["height"], cow_total, level["par"]))

    with open(os.path.join(ROOT, "resources", "level_list.tres"), "w") as handle:
        handle.write(build_level_list(LEVELS))
    print("Wrote %d levels, %d LevelData resources and the campaign list." % (len(LEVELS), len(LEVELS)))


# --------------------------------------------------------------------------
# The maps.
#
# Terrain characters, painted into the grid:
#   #  rock, solid            M  metal block, solid
#   =  thin platform, solid across its top edge only
#   ^  floor spikes, lethal   v  ceiling spikes, lethal
#   :  background decoration, no collision
#   .  empty
#
# `pad` is what a row is filled with before the authored string is painted over
# it, so "row 12 is floor except where I say otherwise" costs one character.
# `border` (default true) makes the outermost columns solid so you cannot fly
# out of the sides.
#
# `marks` place single nodes on tile coordinates:
#   P player spawn   C cow          B boost        K checkpoint
#   G goal           D drifter, patrols right   V drifter, patrols up
#   X chaser
#
# The arc: 1 teaches thrust, 2 teaches the beam, 3 teaches precision, 4 adds the
# drifter, 5 is a vertical climb, 6 adds the chaser and pushes speed, 7 is the
# long flowing showpiece, 8 is everything at once.
# --------------------------------------------------------------------------
LEVELS = [
    {
        "id": "level_01",
        "name": "FIRST CONTACT",
        "par": 30.0,
        "width": 104,
        "height": 14,
        "pad": {0: "#", 12: "#", 13: "#"},
        "rows": {
            1: "." * 46 + "#" * 4,
            2: "." * 46 + "#" * 4,
            3: "." * 47 + "#" * 2,
            8: "." * 66 + "=" * 8,
            12: "#" * 24 + "." * 8 + "#" * 24 + "." * 8 + "#" * 40,
            13: "#" * 24 + "." * 8 + "#" * 24 + "." * 8 + "#" * 40,
        },
        "marks": {
            "P": [(4, 10)],
            "C": [(12, 11), (40, 11), (44, 11), (76, 11), (80, 11), (84, 11)],
            "B": [(34, 7)],
            "K": [(50, 11)],
            "G": [(99, 11)],
        },
    },
    {
        "id": "level_02",
        "name": "PASTURE",
        "par": 38.0,
        "width": 112,
        "height": 14,
        "pad": {0: "#", 12: "#", 13: "#"},
        "rows": {
            6: "." * 40 + "=" * 12,
            9: "." * 16 + "=" * 10 + "." * 44 + "=" * 10,
            12: "#" * 30 + "." * 6 + "#" * 30 + "." * 6 + "#" * 40,
            13: "#" * 30 + "." * 6 + "#" * 30 + "." * 6 + "#" * 40,
        },
        "marks": {
            "P": [(4, 10)],
            "C": [(10, 11), (18, 8), (22, 8), (44, 5), (48, 5),
                  (72, 8), (76, 8), (84, 11), (88, 11), (92, 11)],
            "B": [(60, 8)],
            "K": [(80, 11)],
            "G": [(107, 11)],
        },
    },
    {
        "id": "level_03",
        "name": "NEEDLE",
        "par": 42.0,
        "width": 112,
        "height": 16,
        "pad": {0: "#", 14: "#", 15: "#"},
        "rows": {
            1: "." * 20 + "#" * 6 + "." * 14 + "#" * 6 + "." * 14 + "#" * 6 + "." * 14 + "#" * 6,
            2: "." * 20 + "#" * 6 + "." * 14 + "#" * 6 + "." * 14 + "#" * 6 + "." * 14 + "#" * 6,
            3: "." * 20 + "#" * 6 + "." * 14 + "#" * 6 + "." * 14 + "#" * 6 + "." * 14 + "#" * 6,
            4: "." * 20 + "#" * 6 + "." * 14 + "#" * 6 + "." * 14 + "#" * 6 + "." * 14 + "#" * 6,
            5: "." * 20 + "#" * 6 + "." * 14 + "#" * 6 + "." * 14 + "#" * 6 + "." * 14 + "#" * 6,
            6: "." * 20 + "#" * 6 + "." * 14 + "#" * 6 + "." * 14 + "#" * 6 + "." * 14 + "#" * 6,
            7: "." * 20 + "#" * 6 + "." * 14 + "#" * 6 + "." * 14 + "#" * 6 + "." * 14 + "#" * 6,
            8: "." * 20 + "#" * 6 + "." * 14 + "#" * 6 + "." * 14 + "#" * 6 + "." * 14 + "#" * 6,
            9: ("." * 20 + "#" * 6 + "." * 4 + "^" * 6 + "." * 4 + "#" * 6 + "." * 4 + "^" * 6
                + "." * 4 + "#" * 6 + "." * 4 + "^" * 6 + "." * 4 + "#" * 6 + "." * 4 + "^" * 6),
            10: ("." * 20 + "v" * 6 + "." * 4 + "#" * 6 + "." * 4 + "v" * 6 + "." * 4 + "#" * 6
                 + "." * 4 + "v" * 6 + "." * 4 + "#" * 6 + "." * 4 + "v" * 6 + "." * 4 + "#" * 6),
            11: "." * 30 + "#" * 6 + "." * 14 + "#" * 6 + "." * 14 + "#" * 6 + "." * 14 + "#" * 6,
            12: "." * 30 + "#" * 6 + "." * 14 + "#" * 6 + "." * 14 + "#" * 6 + "." * 14 + "#" * 6,
            13: "." * 30 + "#" * 6 + "." * 14 + "#" * 6 + "." * 14 + "#" * 6 + "." * 14 + "#" * 6,
        },
        "marks": {
            "P": [(4, 12)],
            "C": [(10, 13), (26, 13), (46, 13), (66, 13), (86, 13), (100, 13)],
            "B": [(14, 6)],
            "K": [(56, 13)],
            "G": [(107, 13)],
        },
    },
    {
        "id": "level_04",
        "name": "DRIFT",
        "par": 46.0,
        "width": 120,
        "height": 14,
        "pad": {0: "#", 12: "#", 13: "#"},
        "rows": {
            5: "." * 60 + "=" * 10,
            7: "." * 24 + "=" * 8,
            9: "." * 90 + "=" * 8,
            12: "#" * 40 + "." * 8 + "#" * 30 + "." * 8 + "#" * 34,
            13: "#" * 40 + "." * 8 + "#" * 30 + "." * 8 + "#" * 34,
        },
        "marks": {
            "P": [(4, 10)],
            "C": [(10, 11), (26, 6), (30, 6), (62, 4), (66, 4), (92, 8), (96, 8), (110, 11)],
            "B": [(36, 9)],
            "K": [(50, 11)],
            "D": [(20, 6), (56, 8), (84, 5)],
            "V": [(44, 9), (72, 9), (100, 9)],
            "G": [(115, 11)],
        },
    },
    {
        "id": "level_05",
        "name": "ASCENT",
        "par": 50.0,
        "width": 28,
        "height": 44,
        "pad": {0: "#", 43: "#"},
        "rows": {
            4: "." * 10 + "=" * 10,
            8: "." * 4 + "=" * 10,
            12: "." * 14 + "=" * 10,
            16: "." * 4 + "=" * 10,
            20: "." * 14 + "=" * 10,
            24: "." * 4 + "=" * 10,
            28: "." * 14 + "=" * 10,
            32: "." * 4 + "=" * 10,
            36: "." * 14 + "=" * 10,
            40: "." * 4 + "=" * 10,
        },
        "marks": {
            "P": [(3, 41)],
            "C": [(6, 39), (10, 39), (16, 35), (20, 35), (6, 31),
                  (16, 27), (6, 23), (16, 19), (6, 15), (16, 11)],
            "B": [(13, 22)],
            "K": [(5, 31), (15, 19)],
            "V": [(13, 38), (13, 26), (13, 14)],
            "G": [(13, 3)],
        },
    },
    {
        "id": "level_06",
        "name": "PURSUIT",
        "par": 52.0,
        "width": 128,
        "height": 14,
        "pad": {0: "#", 12: "#", 13: "#"},
        "rows": {
            3: "." * 70 + "=" * 12,
            6: "." * 20 + "=" * 10 + "." * 30 + "=" * 10,
            12: "#" * 30 + "." * 6 + "#" * 24 + "." * 6 + "#" * 24 + "." * 6 + "#" * 32,
            13: "#" * 30 + "." * 6 + "#" * 24 + "." * 6 + "#" * 24 + "." * 6 + "#" * 32,
        },
        "marks": {
            "P": [(4, 10)],
            "C": [(10, 11), (24, 5), (28, 5), (66, 11), (84, 11), (112, 11), (116, 11)],
            "B": [(34, 8), (90, 8)],
            "K": [(70, 11)],
            "D": [(58, 4)],
            "X": [(40, 7), (74, 6), (100, 8)],
            "G": [(123, 11)],
        },
    },
    {
        "id": "level_07",
        "name": "OPEN THROTTLE",
        "par": 58.0,
        "width": 176,
        "height": 16,
        "pad": {0: "#", 14: "#", 15: "#"},
        "rows": {
            1: "." * 84 + "#" * 10,
            2: "." * 84 + "#" * 10,
            3: "." * 86 + "v" * 6,
            6: "." * 46 + "=" * 14 + "." * 40 + "=" * 14,
            10: "." * 20 + "=" * 12 + "." * 36 + "=" * 12 + "." * 36 + "=" * 12,
            14: "#" * 36 + "." * 10 + "#" * 34 + "." * 10 + "#" * 40 + "." * 10 + "#" * 36,
            15: "#" * 36 + "." * 10 + "#" * 34 + "." * 10 + "#" * 40 + "." * 10 + "#" * 36,
        },
        "marks": {
            "P": [(4, 12)],
            "C": [(10, 13), (22, 9), (26, 9), (50, 5), (54, 5), (70, 9), (74, 9),
                  (104, 5), (108, 5), (120, 9), (150, 13), (154, 13), (158, 13), (168, 13)],
            "B": [(40, 11), (84, 11), (134, 11)],
            "K": [(60, 13), (120, 13)],
            "D": [(34, 8), (98, 4)],
            "X": [(128, 9)],
            "G": [(171, 13)],
        },
    },
    {
        "id": "level_08",
        "name": "AREA 51",
        "par": 66.0,
        "width": 144,
        "height": 18,
        "pad": {0: "#", 16: "#", 17: "#"},
        "rows": {
            1: "." * 24 + "#" * 8 + "." * 40 + "#" * 8,
            2: "." * 24 + "#" * 8 + "." * 40 + "#" * 8,
            3: "." * 24 + "v" * 8 + "." * 40 + "v" * 8,
            4: "." * 50 + "=" * 14 + "." * 40 + "M" * 8,
            8: "." * 16 + "=" * 10 + "." * 44 + "=" * 10 + "." * 30 + "=" * 12,
            12: "." * 32 + "=" * 12 + "." * 30 + "=" * 12,
            15: "." * 60 + "^" * 10,
            16: "#" * 24 + "." * 8 + "#" * 28 + "." * 8 + "#" * 28 + "." * 8 + "#" * 40,
            17: "#" * 24 + "." * 8 + "#" * 28 + "." * 8 + "#" * 28 + "." * 8 + "#" * 40,
        },
        "marks": {
            "P": [(4, 14)],
            "C": [(10, 15), (18, 7), (22, 7), (36, 11), (40, 11), (54, 3), (58, 3),
                  (72, 7), (76, 7), (90, 15), (112, 7), (116, 7), (130, 15), (134, 15)],
            "B": [(28, 12), (64, 12), (100, 12)],
            "K": [(50, 15), (104, 15)],
            "D": [(44, 9), (108, 13)],
            "V": [(86, 13)],
            "X": [(70, 10), (124, 12)],
            "G": [(139, 15)],
        },
    },
]


if __name__ == "__main__":
    main()
