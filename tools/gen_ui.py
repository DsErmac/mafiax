"""UI icons, logo, menu / loading backgrounds."""
from artlib import *

YEL, ORG, RED, BLU, GRN, PUR, WHT, GRY = (rgb(h) for h in ("#ffc933", "#ff8c3a", "#ff4f5e", "#3aa0ff", "#47d16c", "#a066ff", "#ffffff", "#9aa4b8"))
DARK = rgb("#2a2150")


def icon(name):
    c = Canvas(64, 64)
    if name == "sun":
        for k in range(8):
            a = k * math.pi / 4
            c.line([(32 + math.cos(a) * 20, 32 + math.sin(a) * 20), (32 + math.cos(a) * 28, 32 + math.sin(a) * 28)], OUT, 6)
            c.line([(32 + math.cos(a) * 20, 32 + math.sin(a) * 20), (32 + math.cos(a) * 28, 32 + math.sin(a) * 28)], YEL, 3)
        c.el(16, 16, 48, 48, YEL, ow=2.5)
        c.el(22, 20, 32, 28, rgb("#fff3a0"), outline=None)
    elif name == "moon":
        c.el(10, 8, 54, 52, rgb("#ffe58a"), ow=2.5)
        c.el(26, 2, 66, 46, rgb("#00000000"), outline=None)
        im = c.im
        mask = Image.new("L", im.size, 0)
        ImageDraw.Draw(mask).ellipse([30 * S, 2 * S, 70 * S, 46 * S], fill=255)
        im.paste((0, 0, 0, 0), (0, 0), mask)
        c.d = ImageDraw.Draw(c.im)
        c.arc((10, 8, 54, 52), 100, 260, OUT, 2.5)
        c.arc((30, 2, 70, 46), 105, 255, OUT, 2.5)
        c.el(18, 28, 24, 34, rgb("#e6c85a"), outline=None)
    elif name == "clock":
        c.el(6, 6, 58, 58, WHT, ow=3)
        c.el(10, 10, 54, 54, rgb("#f0f4ff"), outline=None)
        c.line([(32, 32), (32, 16)], OUT, 3.5)
        c.line([(32, 32), (44, 38)], OUT, 3.5)
        c.el(29, 29, 35, 35, RED, ow=1.5)
    elif name == "skull":
        c.rr(10, 8, 54, 42, 16, WHT, ow=2.5)
        c.rr(20, 38, 44, 56, 4, WHT, ow=2.5)
        for x in (24, 32, 40):
            c.line([(x, 46), (x, 55)], OUT, 1.5)
        c.el(16, 22, 29, 36, OUT, outline=None)
        c.el(35, 22, 48, 36, OUT, outline=None)
        c.poly([(32, 34), (28, 42), (36, 42)], OUT, outline=None)
    elif name == "ghost":
        c.poly([(12, 56), (12, 28)], WHT, outline=None)
        c.rr(12, 8, 52, 56, 20, WHT, ow=2.5)
        for x in (12, 24, 36):
            c.poly([(x, 50), (x + 6, 60), (x + 12, 50)], WHT, ow=2.5)
        c.rr(14, 46, 50, 52, 0, WHT, outline=None)
        c.el(20, 24, 28, 36, OUT, outline=None)
        c.el(36, 24, 44, 36, OUT, outline=None)
        c.el(29, 38, 35, 46, OUT, outline=None)
    elif name == "ballot":
        c.rr(8, 24, 56, 58, 6, BLU, ow=2.5)
        c.rr(14, 28, 50, 34, 2, rgb("#1a5a9a"), outline=None)
        c.rr(18, 6, 46, 40, 3, WHT, ow=2)
        c.line([(24, 22), (30, 28), (40, 14)], GRN, 4)
    elif name == "briefcase":
        c.rr(16, 6, 48, 22, 5, None, ow=3)
        c.rr(6, 18, 58, 54, 6, rgb("#a8743a"), ow=2.5)
        c.vgrad((8, 20, 56, 36), rgb("#c8945a"), rgb("#a8743a"), r=5)
        c.rr(6, 18, 58, 54, 6, None, ow=2.5)
        c.rr(26, 30, 38, 40, 2, YEL, ow=1.5)
    elif name == "pistol":
        c.rr(8, 14, 54, 30, 4, rgb("#5a6478"), ow=2.5)
        c.rr(40, 10, 58, 24, 3, rgb("#7a859a"), ow=2)
        c.poly([(12, 28), (30, 28), (28, 52), (14, 52)], rgb("#3a3a4a"), ow=2.5)
        c.arc((24, 28, 40, 42), 0, 180, OUT, 2.5)
    elif name == "search":
        c.el(8, 8, 40, 40, rgb("#bfe9ff", 220), ow=3.5)
        c.el(13, 12, 22, 20, rgb("#ffffff", 200), outline=None)
        c.line([(37, 37), (56, 56)], OUT, 8)
        c.line([(37, 37), (56, 56)], rgb("#a8743a"), 4)
    elif name == "crown":
        c.poly([(8, 46), (6, 18), (20, 32), (32, 12), (44, 32), (58, 18), (56, 46)], YEL, ow=2.5)
        c.rr(8, 44, 56, 54, 3, ORG, ow=2.5)
        for x, col in ((20, RED), (32, BLU), (44, GRN)):
            c.el(x - 3, 46, x + 3, 52, col, ow=1)
    elif name == "gear":
        for k in range(8):
            a = k * math.pi / 4
            c.line([(32 + math.cos(a) * 18, 32 + math.sin(a) * 18), (32 + math.cos(a) * 25, 32 + math.sin(a) * 25)], OUT, 11)
            c.line([(32 + math.cos(a) * 18, 32 + math.sin(a) * 18), (32 + math.cos(a) * 25, 32 + math.sin(a) * 25)], GRY, 7)
        c.el(10, 10, 54, 54, GRY, ow=2.5)
        c.el(23, 23, 41, 41, rgb("#2a2150"), ow=2)
    elif name == "play":
        c.poly([(16, 8), (54, 32), (16, 56)], WHT, ow=3)
    elif name == "people":
        for (x, col) in ((18, BLU), (46, RED)):
            c.el(x - 8, 10, x + 8, 26, rgb("#ffd3a8"), ow=2)
            c.rr(x - 11, 28, x + 11, 52, 8, col, ow=2)
        c.el(24, 6, 40, 24, rgb("#ffd3a8"), ow=2.5)
        c.rr(19, 26, 45, 58, 10, GRN, ow=2.5)
    elif name == "door":
        c.rr(14, 6, 50, 58, 4, rgb("#9a6236"), ow=3)
        c.rr(19, 11, 45, 53, 2, rgb("#b57a46"), outline=None)
        c.el(38, 30, 44, 36, YEL, ow=1.5)
    elif name == "chat":
        c.rr(6, 8, 58, 42, 12, WHT, ow=3)
        c.poly([(16, 40), (14, 56), (30, 42)], WHT, ow=3)
        c.rr(10, 36, 30, 44, 0, WHT, outline=None)
        for x in (20, 32, 44):
            c.el(x - 3, 21, x + 3, 27, OUT, outline=None)
    elif name == "check":
        c.line([(12, 34), (26, 48), (52, 14)], OUT, 12)
        c.line([(12, 34), (26, 48), (52, 14)], GRN, 7)
    elif name == "cross":
        c.line([(14, 14), (50, 50)], OUT, 12)
        c.line([(50, 14), (14, 50)], OUT, 12)
        c.line([(14, 14), (50, 50)], RED, 7)
        c.line([(50, 14), (14, 50)], RED, 7)
    elif name == "heart":
        c.el(8, 10, 34, 36, RED, ow=2.5)
        c.el(30, 10, 56, 36, RED, ow=2.5)
        c.poly([(10, 28), (54, 28), (32, 56)], RED, ow=2.5)
        c.rr(14, 22, 50, 32, 0, RED, outline=None)
        c.el(15, 15, 23, 22, rgb("#ff9aa4"), outline=None)
    elif name == "info":
        c.el(6, 6, 58, 58, BLU, ow=3)
        c.el(28, 14, 36, 22, WHT, outline=None)
        c.rr(28, 26, 36, 48, 3, WHT, outline=None)
    elif name == "exit":
        c.rr(8, 8, 34, 56, 3, rgb("#9a6236"), ow=2.5)
        c.line([(26, 32), (54, 32)], OUT, 9)
        c.line([(26, 32), (54, 32)], WHT, 5)
        c.poly([(46, 20), (60, 32), (46, 44)], WHT, ow=2.5)
    elif name == "volume":
        c.poly([(8, 24), (20, 24), (34, 10), (34, 54), (20, 40), (8, 40)], WHT, ow=2.5)
        c.arc((30, 20, 46, 44), -60, 60, OUT, 6)
        c.arc((30, 20, 46, 44), -60, 60, WHT, 3)
        c.arc((34, 12, 58, 52), -60, 60, OUT, 6)
        c.arc((34, 12, 58, 52), -60, 60, WHT, 3)
    elif name == "mute":
        c.poly([(8, 24), (20, 24), (34, 10), (34, 54), (20, 40), (8, 40)], WHT, ow=2.5)
        c.line([(42, 22), (58, 42)], OUT, 8)
        c.line([(58, 22), (42, 42)], OUT, 8)
        c.line([(42, 22), (58, 42)], RED, 4)
        c.line([(58, 22), (42, 42)], RED, 4)
    elif name == "fullscreen":
        for (x, y, dx, dy) in ((10, 10, 1, 1), (54, 10, -1, 1), (10, 54, 1, -1), (54, 54, -1, -1)):
            c.line([(x, y + dy * 16), (x, y), (x + dx * 16, y)], OUT, 9)
            c.line([(x, y + dy * 16), (x, y), (x + dx * 16, y)], WHT, 5)
    elif name == "copy":
        c.rr(8, 14, 38, 56, 4, rgb("#d0d6e6"), ow=2.5)
        c.rr(24, 6, 56, 48, 4, WHT, ow=2.5)
        for y in (18, 26, 34):
            c.line([(30, y), (50, y)], rgb("#7a859a"), 2)
    elif name == "trophy":
        c.rr(18, 6, 46, 34, 8, YEL, ow=2.5)
        c.arc((6, 8, 24, 26), 90, 270, OUT, 3)
        c.arc((40, 8, 58, 26), -90, 90, OUT, 3)
        c.rr(28, 32, 36, 46, 0, YEL, ow=2)
        c.rr(18, 44, 46, 56, 3, ORG, ow=2.5)
        c.el(26, 12, 32, 20, rgb("#fff3a0"), outline=None)
    elif name == "mask":
        c.poly([(6, 14), (32, 8), (58, 14), (54, 40), (32, 58), (10, 40)], rgb("#3a3a4a"), ow=2.5)
        c.poly([(14, 24), (28, 24), (24, 34), (14, 32)], YEL, ow=1.5)
        c.poly([(50, 24), (36, 24), (40, 34), (50, 32)], YEL, ow=1.5)
    elif name == "bell":
        c.poly([(14, 46), (18, 22), (26, 10), (38, 10), (46, 22), (50, 46)], YEL, ow=2.5)
        c.rr(10, 44, 54, 50, 3, ORG, ow=2.5)
        c.el(27, 48, 37, 58, ORG, ow=2)
    elif name == "home":
        c.poly([(6, 32), (32, 8), (58, 32)], RED, ow=2.5)
        c.rr(14, 30, 50, 56, 3, rgb("#ffd9a0"), ow=2.5)
        c.rr(27, 40, 37, 56, 2, rgb("#7a4a2a"), ow=1.5)
    elif name == "shield":
        c.poly([(8, 10), (32, 4), (56, 10), (52, 38), (32, 58), (12, 38)], BLU, ow=2.5)
        c.poly([(32, 10), (50, 14), (47, 36), (32, 52)], rgb("#5ab4ff"), outline=None)
    elif name == "knife":
        c.poly([(12, 52), (44, 10), (50, 16), (22, 56)], rgb("#cfd6e4"), ow=2.5)
        c.rr(8, 44, 24, 60, 3, rgb("#7a4a2a"), ow=2.5)
    elif name == "hand":
        c.rr(14, 28, 50, 56, 10, rgb("#ffd3a8"), ow=2.5)
        for x in (14, 24, 34, 44):
            c.rr(x, 8 + (x % 20) // 3, x + 9, 34, 4, rgb("#ffd3a8"), ow=2)
    return c.out()


ICONS = ["sun", "moon", "clock", "skull", "ghost", "ballot", "briefcase", "pistol", "search", "crown", "gear", "play",
         "people", "door", "chat", "check", "cross", "heart", "info", "exit", "volume", "mute", "fullscreen", "copy",
         "trophy", "mask", "bell", "home", "shield", "knife", "hand"]


def logo():
    w, h = 760, 260
    base = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    f = ImageFont.truetype(FONT_BOLD, 150)
    f2 = ImageFont.truetype(FONT_BOLD, 220)

    def layer(text, font, pos, fill_top, fill_bot, stroke, angle=0):
        txt = Image.new("L", (w, h), 0)
        ImageDraw.Draw(txt).text(pos, text, font=font, fill=255, anchor="ls")
        outline = Image.new("L", (w, h), 0)
        ImageDraw.Draw(outline).text(pos, text, font=font, fill=255, anchor="ls", stroke_width=stroke)
        if angle:
            txt = txt.rotate(angle, resample=Image.BICUBIC, center=pos)
            outline = outline.rotate(angle, resample=Image.BICUBIC, center=pos)
        shadow = Image.new("RGBA", (w, h), (10, 5, 30, 150))
        sh = Image.new("RGBA", (w, h), (0, 0, 0, 0))
        sh.paste(shadow, (0, 12), outline)
        grad = vertical_gradient(w, h, fill_top, fill_bot)
        out = Image.new("RGBA", (w, h), (0, 0, 0, 0))
        out.paste(Image.new("RGBA", (w, h), OUT), (0, 0), outline)
        out2 = Image.new("RGBA", (w, h), (0, 0, 0, 0))
        out2.paste(grad, (0, 0), txt)
        res = Image.new("RGBA", (w, h), (0, 0, 0, 0))
        res.alpha_composite(sh)
        res.alpha_composite(out)
        res.alpha_composite(out2)
        return res

    base.alpha_composite(layer("MAFIA", f, (20, 190), rgb("#ffffff"), rgb("#ffc933"), 10))
    base.alpha_composite(layer("X", f2, (520, 215), rgb("#ff8a8a"), rgb("#e0243a"), 12, angle=-6))
    return base


def sky(w=1920, h=1080):
    im = vertical_gradient(w, h, rgb("#1a1245"), rgb("#7a3a9a"))
    d = ImageDraw.Draw(im)
    top = vertical_gradient(w, h // 2, (0, 0, 0, 0), rgb("#ff7a6a", 90))
    im.alpha_composite(top, (0, h // 2 - 120))
    rnd = random.Random(7)
    for _ in range(190):
        x, y = rnd.randrange(w), rnd.randrange(int(h * 0.62))
        r = rnd.choice([1, 1, 1, 2, 2, 3])
        a = rnd.randint(120, 255)
        d.ellipse([x, y, x + r, y + r], fill=(255, 245, 220, a))
    return im


def moon():
    c = Canvas(300, 300)
    c.glow(150, 150, 150, (255, 235, 170), 0.55)
    c.el(70, 70, 230, 230, rgb("#fff3c0"), outline=None)
    c.vgrad((70, 70, 230, 230), rgb("#fffbe0"), rgb("#ffe58a"), shape="ellipse")
    for (x, y, r) in ((110, 110, 18), (160, 150, 24), (130, 180, 12), (190, 110, 10)):
        c.el(x - r, y - r, x + r, y + r, rgb("#f0d070"), outline=None)
    return c.out()


def cloud(seed):
    rnd = random.Random(seed)
    c = Canvas(420, 140)
    x = 40
    while x < 360:
        r = rnd.randint(26, 46)
        c.el(x - r, 100 - r * 1.3, x + r, 100 + r * 0.45, rgb("#5a3a8a", 230), outline=None)
        x += rnd.randint(34, 56)
    c.rr(30, 84, 390, 118, 16, rgb("#5a3a8a", 230), outline=None)
    return c.out().filter(ImageFilter.GaussianBlur(1.2))


def skyline(w, h, base_col, win_col, seed, min_h, max_h, windows=True):
    c = Canvas(w, h)
    rnd = random.Random(seed)
    x = -20
    while x < w:
        bw = rnd.randint(70, 150)
        bh = rnd.randint(min_h, max_h)
        top = h - bh
        c.rr(x, top, x + bw, h + 20, 4, base_col, outline=None)
        kind = rnd.random()
        if kind < 0.3:      # pitched roof
            c.poly([(x - 6, top + 2), (x + bw / 2, top - 38), (x + bw + 6, top + 2)], shade(base_col, 0.85), outline=None)
        elif kind < 0.45:   # tower
            c.rr(x + bw / 2 - 14, top - 60, x + bw / 2 + 14, top + 4, 3, base_col, outline=None)
            c.poly([(x + bw / 2 - 20, top - 58), (x + bw / 2, top - 96), (x + bw / 2 + 20, top - 58)], shade(base_col, 0.85), outline=None)
        if rnd.random() < 0.5:
            c.rr(x + bw - 26, top - 24, x + bw - 14, top + 4, 1, base_col, outline=None)
        if windows:
            for wy in range(top + 24, h - 20, 34):
                for wx in range(x + 16, x + bw - 22, 30):
                    if rnd.random() < 0.55:
                        c.rr(wx, wy, wx + 14, wy + 20, 2, win_col, outline=None)
        x += bw + rnd.randint(-10, 8)
    return c.out()


def vignette(w=1920, h=1080):
    im = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    px = im.load()
    for y in range(0, h, 1):
        for x in range(0, w, 1):
            pass
    small = Image.new("RGBA", (192, 108))
    sp = small.load()
    for y in range(108):
        for x in range(192):
            d = math.hypot((x - 96) / 96, (y - 54) / 54) / 1.35
            sp[x, y] = (8, 4, 24, int(max(0, min(1, (d - 0.45) / 0.7)) ** 1.5 * 230))
    return small.resize((w, h), Image.BICUBIC)


def spinner():
    c = Canvas(96, 96)
    for k in range(12):
        a = k / 12 * math.tau
        r0, r1 = 28, 42
        col = (255, 201, 51, int(40 + 215 * k / 11))
        c.line([(48 + math.cos(a) * r0, 48 + math.sin(a) * r0), (48 + math.cos(a) * r1, 48 + math.sin(a) * r1)], col, 7)
    return c.out()


def badge(unlocked):
    c = Canvas(72, 72)
    if unlocked:
        c.glow(36, 36, 36, (255, 220, 90), 0.5)
        c.el(5, 5, 67, 67, rgb("#ffc933"), ow=3)
        c.vgrad((9, 9, 63, 63), rgb("#fff0a0"), rgb("#ffb21f"), shape="ellipse")
        c.el(5, 5, 67, 67, None, ow=3)
        c.el(15, 12, 33, 24, rgb("#ffffff", 150), outline=None)
    else:
        c.el(5, 5, 67, 67, rgb("#4a4466"), ow=3)
        c.vgrad((9, 9, 63, 63), rgb("#6a6488"), rgb("#3e3858"), shape="ellipse")
        c.el(5, 5, 67, 67, None, ow=3)
    return c.out()


def slider_grab():
    c = Canvas(40, 40)
    c.el(4, 4, 36, 36, YEL, ow=3)
    c.vgrad((8, 8, 32, 32), rgb("#fff3a0"), YEL, shape="ellipse")
    c.el(4, 4, 36, 36, None, ow=3)
    return c.out()


def main():
    save(badge(True), "assets/ui/badge_on.png")
    save(badge(False), "assets/ui/badge_off.png")
    save(slider_grab(), "assets/ui/slider_grab.png")
    for n in ICONS:
        save(icon(n), f"assets/ui/icon_{n}.png")
    save(logo(), "assets/ui/logo.png")
    save(sky(), "assets/ui/bg_sky.png")
    save(moon(), "assets/ui/bg_moon.png")
    for i in range(3):
        save(cloud(i + 1), f"assets/ui/bg_cloud_{i}.png")
    save(skyline(1920, 420, rgb("#3a2670"), rgb("#ffcf6a", 70), 11, 120, 300, True), "assets/ui/bg_city_far.png")
    save(skyline(1920, 520, rgb("#1c1442"), rgb("#ffd24a"), 12, 170, 380, True), "assets/ui/bg_city_near.png")
    save(vignette(), "assets/ui/vignette.png")
    save(spinner(), "assets/ui/spinner.png")


if __name__ == "__main__":
    main()
