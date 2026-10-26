"""Characters (10 colour variants x 4 walk frames), role portraits and shadows."""
from artlib import *

BODY = ["#ff5a5f", "#3aa0ff", "#4cd964", "#ffc933", "#a066ff", "#ff8c3a", "#27c9b8", "#ff7ac6", "#d9dee8", "#a8744a"]
HAIR = ["#5b3a1e", "#222222", "#e0b040", "#7a3b12", "#cf3a3a", "#3d2a6b", "#111111", "#d8d8d8", "#8a5a2b", "#4a2a12"]
SKIN = ["#ffd3a8", "#f1b98a", "#c98d5f", "#ffd9b8", "#e8a97c", "#b57a52", "#ffd3a8", "#f1b98a", "#d99f72", "#ffd9b8"]
W, H = 48, 64


def accessory(c, i, hair):
    hc = rgb(HAIR[i])
    if i == 1:    # cap
        c.rr(11, 7, 37, 18, 6, rgb("#e8e8f0"))
        c.rr(14, 15, 40, 20, 3, rgb("#c0c4d4"))
    elif i == 2:  # top hat
        c.rr(9, 12, 39, 17, 2, rgb("#2a2a3a"))
        c.rr(14, -1, 34, 14, 3, rgb("#2a2a3a"))
        c.rr(14, 8, 34, 12, 1, rgb("#ff5a5f"), outline=None)
    elif i == 3:  # beanie
        c.rr(11, 6, 37, 18, 8, rgb("#ff8c3a"))
        c.el(21, 2, 27, 8, rgb("#ffe0b0"))
    elif i == 4:  # ponytail
        c.el(10, 9, 38, 22, hc)
        c.el(32, 14, 42, 32, hc)
    elif i == 5:  # headband
        c.el(11, 9, 37, 22, hc)
        c.rr(11, 13, 37, 17, 1, rgb("#ff5a5f"))
    elif i == 7:  # spikes
        for k in range(5):
            x = 12 + k * 6
            c.poly([(x, 14), (x + 3, 2 + (k % 2) * 2), (x + 6, 14)], hc)
        c.el(11, 9, 37, 20, hc)
    elif i == 9:  # cowboy hat
        c.el(6, 12, 42, 20, rgb("#8b5a2b"))
        c.rr(14, 3, 34, 16, 5, rgb("#a8743a"))
    else:         # messy hair
        c.el(11, 8, 37, 22, hc)
        c.el(10, 11, 18, 22, hc)


def face(c, i):
    c.el(17, 20, 22, 27, rgb("#ffffff"), outline=None)
    c.el(26, 20, 31, 27, rgb("#ffffff"), outline=None)
    c.el(19, 22, 22, 26, OUT, outline=None)
    c.el(28, 22, 31, 26, OUT, outline=None)
    c.el(20, 22, 21.2, 23.2, rgb("#ffffff"), outline=None)
    c.el(29, 22, 30.2, 23.2, rgb("#ffffff"), outline=None)
    c.arc((20, 24, 28, 31), 20, 160, OUT, 1.2)
    if i == 6:   # glasses
        c.el(15.5, 19.5, 23, 28, None, outline=OUT, ow=1.2)
        c.el(25, 19.5, 32.5, 28, None, outline=OUT, ow=1.2)
        c.line([(23, 23), (25, 23)], OUT, 1.2)
    if i == 8:   # mustache
        c.rr(18, 28, 30, 31, 1.5, rgb("#4a2a12"), outline=None)


def frame(i, f):
    c = Canvas(W, H)
    bob = -1 if f in (1, 3) else 0
    # legs
    lift_l = 3 if f == 1 else 0
    lift_r = 3 if f == 3 else 0
    pants = shade(rgb(BODY[i]), 0.55)
    c.rr(15, 47 - lift_l, 23, 58 - lift_l, 3, pants)
    c.rr(25, 47 - lift_r, 33, 58 - lift_r, 3, pants)
    c.rr(14, 56 - lift_l, 24, 62 - lift_l, 3, rgb("#3a2a2a"))
    c.rr(24, 56 - lift_r, 34, 62 - lift_r, 3, rgb("#3a2a2a"))
    # arms swing
    sw = 2 if f == 1 else (-2 if f == 3 else 0)
    c.el(6, 34 + bob + sw, 14, 46 + bob + sw, rgb(SKIN[i]))
    c.el(34, 34 + bob - sw, 42, 46 + bob - sw, rgb(SKIN[i]))
    # torso
    body = rgb(BODY[i])
    c.rr(12, 30 + bob, 36, 51 + bob, 7, body)
    c.vgrad((13, 31 + bob, 35, 40 + bob), shade(body, 1.35), body, r=6)
    c.rr(12, 45 + bob, 36, 49 + bob, 2, shade(body, 0.7), outline=None)
    # head
    c.el(11, 8 + bob, 37, 34 + bob, rgb(SKIN[i]))
    c.vgrad((14, 10 + bob, 34, 24 + bob), shade(rgb(SKIN[i]), 1.25), rgb(SKIN[i]), shape="ellipse")
    c2 = Canvas(W, H)
    face(c2, i)
    accessory(c2, i, True)
    # shift face/hair with bob
    c.im.alpha_composite(c2.im, (0, bob * S))
    c.d = ImageDraw.Draw(c.im)
    return c.out()


def sheet(i):
    sh = Image.new("RGBA", (W * 4, H))
    for f in range(4):
        sh.paste(frame(i, f), (f * W, 0))
    return sh


def portrait(kind):
    """256x256 role card art."""
    c = Canvas(128, 128)
    bgc = {"citizen": ("#6fd3ff", "#2f7fd6"), "mafia": ("#ff6b6b", "#8a1c3a"), "detective": ("#ffd36b", "#c9742a")}[kind]
    c.vgrad((2, 2, 126, 126), rgb(bgc[0]), rgb(bgc[1]), r=18)
    c.rr(2, 2, 126, 126, 18, None, ow=3)
    # shoulders / coat
    coat = {"citizen": "#4cd964", "mafia": "#2a2a3a", "detective": "#a8743a"}[kind]
    c.rr(22, 84, 106, 140, 22, rgb(coat))
    if kind == "mafia":
        c.poly([(64, 88), (50, 126), (78, 126)], rgb("#ffffff"))
        c.poly([(64, 92), (58, 100), (64, 120), (70, 100)], rgb("#cf3a3a"))
    if kind == "detective":
        c.poly([(40, 86), (64, 118), (60, 90)], rgb("#c89a5a"))
        c.poly([(88, 86), (64, 118), (68, 90)], rgb("#c89a5a"))
    # head
    c.el(36, 30, 92, 92, rgb("#ffd3a8"))
    c.vgrad((40, 34, 88, 64), rgb("#ffe8cc"), rgb("#ffd3a8"), shape="ellipse")
    # eyes
    eye_y = 58
    if kind == "mafia":
        c.rr(40, 52, 88, 66, 5, rgb("#15151f"))     # sunglasses
        c.line([(64, 58), (64, 58)], OUT)
        c.poly([(46, 55), (58, 55), (52, 60)], rgb("#3a3a55"), outline=None)
        c.poly([(70, 55), (82, 55), (76, 60)], rgb("#3a3a55"), outline=None)
        c.line([(78, 76), (86, 84)], rgb("#cf3a3a"), 2)  # scar
    else:
        for x in (52, 76):
            c.el(x - 6, eye_y - 7, x + 6, eye_y + 8, rgb("#ffffff"))
            c.el(x - 3, eye_y - 3, x + 3, eye_y + 5, OUT, outline=None)
            c.el(x - 1.5, eye_y - 2, x + 0.5, eye_y, rgb("#ffffff"), outline=None)
    # mouth
    if kind == "citizen":
        c.arc((52, 66, 76, 84), 15, 165, OUT, 2.5)
    elif kind == "mafia":
        c.line([(54, 78), (74, 78)], OUT, 2.5)
        c.rr(60, 78, 70, 86, 2, rgb("#7a4a2a"))     # cigar
        c.el(68, 74, 72, 78, rgb("#ff9a3a"), outline=None)
    else:
        c.arc((54, 68, 74, 82), 20, 160, OUT, 2.5)
        c.rr(50, 76, 78, 80, 2, rgb("#4a2a12"), outline=None)  # moustache
    # hats
    if kind == "citizen":
        c.rr(38, 22, 90, 40, 10, rgb("#ffc933"))
        c.rr(34, 36, 96, 44, 5, rgb("#e0a010"))
    elif kind == "mafia":
        c.el(26, 36, 102, 52, rgb("#1a1a24"))
        c.rr(40, 12, 88, 44, 10, rgb("#1a1a24"))
        c.rr(40, 32, 88, 40, 2, rgb("#cf3a3a"), outline=None)
    else:
        c.el(24, 36, 104, 54, rgb("#8b5a2b"))
        c.rr(40, 14, 88, 44, 12, rgb("#a8743a"))
        c.rr(40, 32, 88, 39, 2, rgb("#5a3a1a"), outline=None)
        # magnifier
        c.el(88, 76, 112, 100, rgb("#bfe9ff", 200), ow=3)
        c.line([(92, 98), (84, 110)], OUT, 4)
    return c.out().resize((256, 256), Image.LANCZOS)


def shadow():
    c = Canvas(48, 20)
    c.el(2, 2, 46, 18, (0, 0, 0, 90), outline=None)
    return c.out().filter(ImageFilter.GaussianBlur(1.5))


def main():
    for i in range(10):
        save(sheet(i), f"assets/sprites/char_{i}.png")
    for k in ("citizen", "mafia", "detective"):
        save(portrait(k), f"assets/ui/portrait_{k}.png")
    save(shadow(), "assets/sprites/shadow.png")
    # avatar heads for lists (64x64): crop head from idle frame, scaled
    for i in range(10):
        fr = frame(i, 0).crop((6, 2, 42, 38)).resize((72, 72), Image.LANCZOS)
        bg = Canvas(80, 80)
        bg.vgrad((2, 2, 78, 78), shade(rgb(BODY[i]), 1.25), shade(rgb(BODY[i]), 0.8), shape="ellipse")
        bg.el(2, 2, 78, 78, None, ow=3)
        im = bg.out()
        im.alpha_composite(fr, (4, 6))
        save(im, f"assets/ui/avatar_{i}.png")


if __name__ == "__main__":
    main()
