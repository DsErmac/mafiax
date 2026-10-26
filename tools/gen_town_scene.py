"""Splices the decorated world (ground, roads, houses, props) into scenes/town/Town.tscn.
The game-logic nodes below `Players` are left untouched."""
import math
import random
import re

PATH = "scenes/town/Town.tscn"
t = open(PATH).read()

# --- ext resources (idempotent)
NEW_EXT = {
    "dn": '[ext_resource type="Script" path="res://scripts/core/day_night.gd" id="dn"]',
    "prop": '[ext_resource type="PackedScene" path="res://scenes/environment/Prop.tscn" id="prop"]',
    "lamp": '[ext_resource type="PackedScene" path="res://scenes/environment/Lamp.tscn" id="lamp"]',
    "grass": '[ext_resource type="Texture2D" path="res://assets/sprites/grass.png" id="grass"]',
    "road_h": '[ext_resource type="Texture2D" path="res://assets/sprites/road_h.png" id="road_h"]',
    "road_v": '[ext_resource type="Texture2D" path="res://assets/sprites/road_v.png" id="road_v"]',
    "plaza": '[ext_resource type="Texture2D" path="res://assets/sprites/plaza.png" id="plaza"]',
    "keyhint": '[ext_resource type="PackedScene" path="res://scenes/ui/KeyHint.tscn" id="keyhint"]',
}
for name in ("tree_0", "tree_1", "bush", "flowers", "bench", "barrel", "rock"):
    NEW_EXT["t_" + name] = f'[ext_resource type="Texture2D" path="res://assets/sprites/{name}.png" id="t_{name}"]'
for k, line in NEW_EXT.items():
    if f'id="{k}"]' not in t:
        t = t.replace('[ext_resource type="Resource"', line + "\n[ext_resource type=\"Resource\"", 1)
t = re.sub(r"load_steps=\d+", "load_steps=120", t, 1)

rnd = random.Random(21)
nodes = ['[node name="Town" type="Node2D"]\ny_sort_enabled = true\nscript = ExtResource("1")\n']
nodes.append('[node name="DayNight" type="CanvasModulate" parent="." node_paths=PackedStringArray("match_controller")]\nscript = ExtResource("dn")\nmatch_controller = NodePath("../MatchController")\n')


def sprite(name, tex, x, y, z, region=None, scale=None, repeat=False):
    s = f'[node name="{name}" type="Sprite2D" parent="Backdrop"]\nz_index = {z}\nposition = Vector2({x}, {y})\n'
    if repeat:
        s += "texture_repeat = 2\n"
    s += f'texture = ExtResource("{tex}")\n'
    if region:
        s += f"region_enabled = true\nregion_rect = Rect2(0, 0, {region[0]}, {region[1]})\n"
    if scale:
        s += f"scale = Vector2({scale[0]}, {scale[1]})\n"
    return s + "\n"


nodes.append('[node name="Backdrop" type="Node2D" parent="."]\n')
nodes.append(sprite("Ground", "grass", 0, 0, -30, (2200, 1500), repeat=True))
nodes.append(sprite("StreetNorthSouth", "road_v", 0, 0, -28, (64, 1200), repeat=True))
nodes.append(sprite("StreetEastWest", "road_h", 0, 0, -28, (1800, 64), repeat=True))
nodes.append(sprite("StreetSouth", "road_h", 0, 330, -28, (1760, 64), repeat=True))
nodes.append(sprite("Plaza", "plaza", 0, 0, -26, scale=(1.4, 1.4)))
HX = [-660, -330, 0, 330, 660]
HY = [-220, 220]
names = ["Alice", "Bram", "Cora", "Dmitri", "Elena", "Farid", "Gita", "Hugo", "Iris", "Jon"]
order = [(-330, -220), (0, -220), (330, -220), (-330, 220), (0, 220), (330, 220), (-660, -220), (660, -220), (-660, 220), (660, 220)]
for i, (hx, hy) in enumerate(order):
    if hy < 0:
        nodes.append(sprite(f"Path{i}", "road_v", hx, -96, -27, (64, 128), (0.55, 1.0), repeat=True))
nodes.append('[node name="Fountain" parent="." instance=ExtResource("4")]\n')
nodes.append('[node name="Bounds" type="StaticBody2D" parent="."]\n')
for i, n in enumerate(["Top", "Bottom", "Left", "Right"]):
    pos = [(0, -610), (0, 610), (-910, 0), (910, 0)][i]
    nodes.append(f'[node name="{n}" type="CollisionShape2D" parent="Bounds"]\nposition = Vector2{pos}\nshape = SubResource("b{i}")\n')
for i, (hx, hy) in enumerate(order):
    nodes.append(f'[node name="House{names[i]}" parent="." instance=ExtResource("3")]\nposition = Vector2({hx}, {hy})\nvariant = {i}\nowner_name = ""\n')
nodes.append('[node name="Hideout" parent="." instance=ExtResource("12")]\nposition = Vector2(-720, 440)\n')
nodes.append('[node name="Gallows" parent="." instance=ExtResource("21")]\nposition = Vector2(230, -92)\n')

counter = {"n": 0}


def prop(kind, x, y, extra=""):
    counter["n"] += 1
    base = {"tree_0": 52, "tree_1": 52, "bush": 14, "flowers": 8, "bench": 8, "barrel": 18, "rock": 6}[kind]
    blocks = kind in ("tree_0", "tree_1", "bench", "barrel", "rock")
    rad = {"tree_0": 11, "tree_1": 10, "bench": 16, "barrel": 12, "rock": 14}.get(kind, 0)
    s = f'[node name="{kind.title().replace("_", "")}{counter["n"]}" parent="." instance=ExtResource("prop")]\nposition = Vector2({x:.0f}, {y:.0f})\ntexture = ExtResource("t_{kind}")\nbase_y = {float(base)}\n'
    if blocks:
        s += f"blocks = true\nblock_radius = {float(rad)}\n"
    if rnd.random() < 0.5:
        s += "flip = true\n"
    return s + extra + "\n"


# forest ring
def ring():
    pts = []
    for x in range(-880, 881, 78):
        if abs(x) > 60:
            pts += [(x, -585), (x, 596)]
    for y in range(-520, 521, 78):
        if abs(y) > 60:
            pts += [(-884, y), (884, y)]
    return pts


for (x, y) in ring():
    kind = "tree_0" if rnd.random() < 0.55 else "tree_1"
    nodes.append(prop(kind, x + rnd.randint(-14, 14), y + rnd.randint(-10, 10)))
for (x, y) in [(-880, -600), (880, -600), (-880, 600), (880, 600), (-820, -540), (820, -540), (-820, 560), (820, 560)]:
    nodes.append(prop("tree_0", x, y))
# second inner row of bushes
for x in range(-840, 841, 120):
    if abs(x) > 80:
        nodes.append(prop("bush", x + rnd.randint(-20, 20), -520 + rnd.randint(-8, 8)))
        nodes.append(prop("bush", x + rnd.randint(-20, 20), 540 + rnd.randint(-8, 8)))
# garden bits at each house
for (hx, hy) in order:
    nodes.append(prop("bush", hx - 66, hy + 30))
    nodes.append(prop("bush", hx + 66, hy + 30))
    nodes.append(prop("flowers", hx - 44, hy + 66))
    nodes.append(prop("flowers", hx + 44, hy + 66))
# plaza
for a in (45, 135, 225, 315):
    r = 118
    nodes.append(prop("bench", math.cos(math.radians(a)) * r, math.sin(math.radians(a)) * r * 0.85 + 6))
for (x, y) in [(-300, -46), (300, 46), (-560, 46), (560, -46), (-46, -300), (46, 300), (-150, 150), (150, -150), (-420, 380), (420, 380), (-250, 300), (250, -300)]:
    nodes.append(f'[node name="Lamp{abs(x)}_{abs(y)}" parent="." instance=ExtResource("lamp")]\nposition = Vector2({x}, {y})\n')
for (x, y) in [(-800, 470), (-650, 480), (-770, 400), (780, 300), (-500, -420), (520, 440), (140, -330)]:
    nodes.append(prop("barrel" if rnd.random() < 0.6 else "rock", x, y))
nodes.append('[node name="KeyHint" parent="." instance=ExtResource("keyhint")]\n')

world = "\n".join(nodes) + "\n"
start = t.index('[node name="Town"')
end = t.index('[node name="Players"')
t = t[:start] + world + t[end:]
open(PATH, "w").write(t)
print("town nodes:", t.count("[node"))
