"""Town tiles, buildings, props, light textures."""
from artlib import *

WALLS = ["#ffd9a0", "#ffb3b3", "#b8e6ff", "#c9f0b0", "#e6c9ff", "#fff3a0", "#ffcfa8", "#b0f0e0", "#f0b8e0", "#d8d0c0"]
ROOFS = ["#d9534f", "#7a4fd6", "#3a7ad9", "#e07b2a", "#2aa876", "#c0392b", "#3d5a99", "#a8473d", "#2a8f9a", "#7d5a3a"]


def grass():
    im = noise_tile(128, 128, rgb("#5fbf5a"), [rgb("#6fd068"), rgb("#52ad4e"), rgb("#78d870")], 1, 260, (2, 5))
    d = ImageDraw.Draw(im)
    rnd = random.Random(5)
    for _ in range(26):
        x, y = rnd.randrange(128), rnd.randrange(128)
        for ox in (-128, 0, 128):
            for oy in (-128, 0, 128):
                d.line([(x + ox, y + oy), (x + ox - 2, y + oy - 5)], fill=rgb("#46a044"), width=1)
                d.line([(x + ox, y + oy), (x + ox + 2, y + oy - 6)], fill=rgb("#46a044"), width=1)
    return im


def road_h():
    c = Canvas(128, 64)
    c.im.paste(noise_tile(128 * S, 64 * S, rgb("#d9b98a"), [rgb("#c9a574"), rgb("#e6cba0"), rgb("#bd9a68")], 3, 500, (4, 14)), (0, 0))
    c.d = ImageDraw.Draw(c.im)
    rnd = random.Random(9)
    for _ in range(14):
        x, y = rnd.randrange(8, 120), rnd.randrange(10, 54)
        c.el(x, y, x + rnd.randint(7, 12), y + rnd.randint(5, 8), rgb("#caa878"), outline=rgb("#b08f5e"), ow=0.8)
    c.rr(-4, -4, 132, 6, 0, rgb("#a98a5c"), outline=None)
    c.rr(-4, 58, 132, 68, 0, rgb("#a98a5c"), outline=None)
    c.rr(-4, 5, 132, 8, 0, rgb("#8a6e44"), outline=None)
    c.rr(-4, 56, 132, 59, 0, rgb("#8a6e44"), outline=None)
    return c.out()


def road_v():
    return road_h().rotate(90, expand=True)


def plaza():
    c = Canvas(300, 300)
    c.el(4, 4, 296, 296, rgb("#cdb48a"), outline=rgb("#8a6e44"), ow=3)
    c.el(18, 18, 282, 282, rgb("#e0cba6"), outline=rgb("#b69a6c"), ow=2)
    rnd = random.Random(2)
    for ring, r in enumerate((128, 96)):
        n = 28 if ring == 0 else 20
        for k in range(n):
            a = k / n * math.tau
            x, y = 150 + math.cos(a) * r, 150 + math.sin(a) * r
            c.el(x - 6, y - 6, x + 6, y + 6, rgb("#d2b98e"), outline=rgb("#a98a5c"), ow=1)
    return c.out()


def house(i):
    wall, roof = rgb(WALLS[i]), rgb(ROOFS[i])
    c = Canvas(128, 128)
    # doorstep path
    c.rr(50, 98, 78, 124, 4, rgb("#d9c39a"), outline=rgb("#a98a5c"), ow=1.2)
    # walls
    c.rr(16, 42, 112, 100, 6, wall)
    c.vgrad((18, 44, 110, 60), shade(wall, 1.25), wall, r=5)
    c.rr(16, 92, 112, 100, 3, shade(wall, 0.7))
    # door
    c.rr(52, 66, 76, 100, 8, rgb("#7a4a2a"))
    c.rr(55, 70, 73, 98, 6, rgb("#9a6236"), outline=None)
    c.el(68, 84, 72, 88, rgb("#ffd54a"))
    # windows
    for x in (24, 86):
        c.rr(x, 62, x + 20, 82, 4, rgb("#9fe3ff"))
        c.rr(x + 2, 64, x + 18, 80, 2, rgb("#d6f4ff"), outline=None)
        c.line([(x + 10, 62), (x + 10, 82)], OUT, 1.2)
        c.line([(x, 72), (x + 20, 72)], OUT, 1.2)
        c.rr(x - 3, 82, x + 23, 87, 2, rgb("#7a4a2a"))
    # roof
    c.poly([(4, 58), (124, 58), (100, 8), (28, 8)], roof)
    c.vgrad((28, 9, 100, 30), shade(roof, 1.3), roof, r=3)
    for k, y in enumerate(range(18, 58, 10)):
        c.line([(30 - k * 6 + 0, y), (98 + k * 6, y)], shade(roof, 0.65), 1.2)
    c.poly([(4, 58), (124, 58), (100, 8), (28, 8)], None, ow=2)
    c.rr(4, 54, 124, 62, 3, shade(roof, 0.8))
    # chimney
    c.rr(88, 2, 104, 24, 2, rgb("#a8473d"))
    c.rr(86, 0, 106, 5, 1, rgb("#8a3a32"))
    return c.out()


def house_glow():
    """Warm window light, shown additively at night."""
    c = Canvas(128, 128)
    for x in (34, 96):
        c.glow(x, 72, 22, (255, 210, 110), 0.95)
    return c.out()


def hideout():
    c = Canvas(140, 120)
    c.poly([(8, 48), (132, 48), (116, 14), (24, 14)], rgb("#3a2a4a"))
    c.rr(14, 44, 126, 104, 5, rgb("#4a3a5a"))
    for y in range(52, 100, 12):
        c.line([(14, y), (126, y)], rgb("#34283f"), 1.2)
    c.rr(54, 62, 86, 104, 8, rgb("#1a1226"))
    c.rr(58, 66, 82, 102, 6, rgb("#271a38"), outline=None)
    c.glow(70, 84, 22, (160, 90, 255), 0.5)
    c.text((70, 80), "?", 20, rgb("#c9a0ff"), stroke=1.2)
    for x in (24, 98):
        c.rr(x, 62, x + 18, 76, 3, rgb("#2a1f3a"))
        c.line([(x + 2, 69), (x + 16, 69)], rgb("#7a4fd6"), 1.5)
    c.poly([(8, 48), (132, 48), (116, 14), (24, 14)], None, ow=2)
    c.rr(8, 44, 132, 52, 3, rgb("#2a1f3a"))
    return c.out()


def fountain():
    c = Canvas(120, 120)
    c.el(4, 8, 116, 116, rgb("#9aa4b8"))
    c.vgrad((6, 10, 114, 110), rgb("#c9d2e4"), rgb("#8a94aa"), shape="ellipse")
    c.el(4, 8, 116, 116, None, ow=2)
    c.el(14, 18, 106, 104, rgb("#4aa8ff"), ow=2)
    c.vgrad((16, 20, 104, 102), rgb("#7fd0ff"), rgb("#3a8fe6"), shape="ellipse")
    for r in (30, 22):
        c.arc((60 - r, 62 - r * 0.8, 60 + r, 62 + r * 0.8), 200, 340, rgb("#c4ecff"), 1.5)
    c.el(44, 40, 76, 72, rgb("#b0bad0"))
    c.vgrad((46, 42, 74, 70), rgb("#dbe3f2"), rgb("#98a3bb"), shape="ellipse")
    c.el(44, 40, 76, 72, None, ow=2)
    c.el(54, 48, 66, 60, rgb("#7fd0ff"), ow=1.5)
    return c.out()


def gallows():
    c = Canvas(110, 130)
    c.rr(6, 100, 100, 122, 3, rgb("#8a5a32"))
    c.vgrad((8, 102, 98, 112), rgb("#b07a46"), rgb("#8a5a32"), r=2)
    c.rr(6, 100, 100, 122, 3, None, ow=2)
    c.rr(20, 8, 34, 104, 2, rgb("#7a4a2a"))
    c.rr(20, 8, 86, 22, 2, rgb("#7a4a2a"))
    c.poly([(34, 22), (56, 22), (34, 44)], rgb("#8a5a32"))
    c.line([(76, 22), (76, 60)], rgb("#e6d3a0"), 3)
    c.line([(76, 22), (76, 60)], rgb("#a98a5c"), 1)
    c.el(68, 56, 84, 74, None, outline=rgb("#e6d3a0"), ow=3)
    return c.out()


def trapdoor():
    c = Canvas(40, 10)
    c.rr(1, 1, 39, 9, 1, rgb("#4a2a14"))
    return c.out()


def tree(kind):
    c = Canvas(112, 128)
    c.el(34, 108, 78, 124, (0, 0, 0, 70), outline=None)
    c.rr(48, 70, 64, 116, 4, rgb("#8a5a32"))
    if kind == 0:
        for (x, y, r, col) in [(56, 36, 34, "#3fae4a"), (34, 56, 26, "#47bb52"), (80, 56, 26, "#47bb52"), (56, 52, 30, "#55cc5e")]:
            c.el(x - r, y - r, x + r, y + r, rgb(col))
        c.vgrad((30, 6, 82, 40), rgb("#8be58f"), rgb("#55cc5e"), shape="ellipse")
        c.el(40, 14, 52, 24, rgb("#b6f5b8", 200), outline=None)
    else:
        for k, (y, w) in enumerate([(70, 38), (48, 32), (28, 24), (10, 16)]):
            c.poly([(56 - w, y + 22), (56 + w, y + 22), (56, y - 14)], rgb(["#2a8f5a", "#32a366", "#3bb874", "#49cb84"][k]))
    return c.out()


def bush():
    c = Canvas(64, 44)
    c.el(6, 36, 58, 44, (0, 0, 0, 60), outline=None)
    for (x, y, r) in [(20, 24, 14), (44, 24, 14), (32, 18, 15)]:
        c.el(x - r, y - r, x + r, y + r, rgb("#43b04c"))
    c.el(26, 8, 40, 18, rgb("#7be082", 180), outline=None)
    for x, y in ((18, 22), (40, 14), (46, 28)):
        c.el(x, y, x + 5, y + 5, rgb("#ff7ac6"), ow=1)
    return c.out()


def flowers():
    c = Canvas(56, 36)
    rnd = random.Random(3)
    for k in range(7):
        x, y = 6 + k * 7 + rnd.randint(-2, 2), 12 + rnd.randint(0, 14)
        col = rgb(rnd.choice(["#ff5a5f", "#ffc933", "#ffffff", "#a066ff", "#ff7ac6"]))
        c.line([(x + 3, y + 6), (x + 3, y + 14)], rgb("#2a8f3a"), 1.5)
        for a in range(5):
            ang = a / 5 * math.tau
            c.el(x + 3 + math.cos(ang) * 3 - 2.2, y + 3 + math.sin(ang) * 3 - 2.2, x + 3 + math.cos(ang) * 3 + 2.2, y + 3 + math.sin(ang) * 3 + 2.2, col, ow=0.7)
        c.el(x + 1.8, y + 1.8, x + 4.2, y + 4.2, rgb("#ffe066"), outline=None)
    return c.out()


def bench():
    c = Canvas(72, 36)
    c.el(6, 28, 66, 36, (0, 0, 0, 60), outline=None)
    c.rr(8, 8, 64, 16, 3, rgb("#a8743a"))
    c.rr(8, 17, 64, 25, 3, rgb("#b8844a"))
    c.rr(10, 24, 16, 33, 1, rgb("#4a3a2a"))
    c.rr(56, 24, 62, 33, 1, rgb("#4a3a2a"))
    return c.out()


def lamp():
    c = Canvas(36, 96)
    c.el(6, 84, 30, 94, (0, 0, 0, 60), outline=None)
    c.rr(15, 18, 21, 88, 2, rgb("#3a3a4a"))
    c.rr(10, 82, 26, 90, 3, rgb("#3a3a4a"))
    c.rr(8, 4, 28, 24, 5, rgb("#ffe58a"))
    c.vgrad((10, 6, 26, 22), rgb("#fff7c4"), rgb("#ffd24a"), r=4)
    c.rr(6, 0, 30, 6, 2, rgb("#3a3a4a"))
    return c.out()


def barrel():
    c = Canvas(36, 44)
    c.el(4, 36, 32, 44, (0, 0, 0, 60), outline=None)
    c.rr(5, 6, 31, 40, 7, rgb("#a8743a"))
    c.vgrad((6, 8, 30, 22), rgb("#c8945a"), rgb("#a8743a"), r=6)
    for y in (14, 30):
        c.rr(5, y, 31, y + 3, 1, rgb("#4a3a2a"), outline=None)
    c.el(5, 2, 31, 14, rgb("#c8945a"))
    return c.out()


def rock():
    c = Canvas(48, 32)
    c.el(4, 24, 44, 32, (0, 0, 0, 60), outline=None)
    c.poly([(4, 26), (10, 10), (24, 4), (38, 10), (44, 26)], rgb("#9aa0b0"))
    c.poly([(10, 12), (24, 5), (30, 12), (20, 16)], rgb("#c6cbd8"), outline=None)
    return c.out()


def fence():
    c = Canvas(64, 36)
    for x in range(2, 64, 14):
        c.rr(x, 8, x + 9, 34, 2, rgb("#f4e6c8"))
        c.poly([(x, 8), (x + 4.5, 2), (x + 9, 8)], rgb("#f4e6c8"))
    c.rr(0, 14, 64, 19, 1, rgb("#d6c39a"))
    c.rr(0, 26, 64, 31, 1, rgb("#d6c39a"))
    return c.out()


def radial(size, color=(255, 255, 255), power=2.0):
    im = Image.new("RGBA", (size, size))
    px = im.load()
    for y in range(size):
        for x in range(size):
            d = math.hypot(x - size / 2, y - size / 2) / (size / 2)
            a = max(0.0, 1 - d) ** power
            px[x, y] = (color[0], color[1], color[2], int(255 * a))
    return im


def dot(size=16):
    c = Canvas(size, size)
    c.el(1, 1, size - 1, size - 1, (255, 255, 255, 255), outline=None)
    return c.out()


def star(size=32, color=(255, 230, 120)):
    c = Canvas(size, size)
    pts = []
    for k in range(10):
        r = size / 2 - 1 if k % 2 == 0 else size / 4.2
        a = -math.pi / 2 + k * math.pi / 5
        pts.append((size / 2 + math.cos(a) * r, size / 2 + math.sin(a) * r))
    c.poly(pts, color + (255,), outline=OUT, ow=1)
    return c.out()


def confetti():
    c = Canvas(12, 20)
    c.rr(1, 1, 11, 19, 2, (255, 255, 255, 255), outline=None)
    return c.out()


def main():
    save(grass(), "assets/sprites/grass.png")
    save(road_h(), "assets/sprites/road_h.png")
    save(road_v(), "assets/sprites/road_v.png")
    save(plaza(), "assets/sprites/plaza.png")
    for i in range(10):
        save(house(i), f"assets/sprites/house_{i}.png")
    save(house_glow(), "assets/sprites/house_glow.png")
    save(hideout(), "assets/sprites/hideout.png")
    save(fountain(), "assets/sprites/fountain.png")
    save(gallows(), "assets/sprites/gallows.png")
    save(trapdoor(), "assets/sprites/trapdoor.png")
    save(tree(0), "assets/sprites/tree_0.png")
    save(tree(1), "assets/sprites/tree_1.png")
    save(bush(), "assets/sprites/bush.png")
    save(flowers(), "assets/sprites/flowers.png")
    save(bench(), "assets/sprites/bench.png")
    save(lamp(), "assets/sprites/lamp.png")
    save(barrel(), "assets/sprites/barrel.png")
    save(rock(), "assets/sprites/rock.png")
    save(fence(), "assets/sprites/fence.png")
    save(radial(256, (255, 236, 170), 1.6), "assets/vfx/light.png")
    save(radial(256, (255, 255, 255), 2.4), "assets/vfx/soft.png")
    save(dot(), "assets/vfx/dot.png")
    save(star(), "assets/vfx/star.png")
    save(confetti(), "assets/vfx/confetti.png")


if __name__ == "__main__":
    main()
