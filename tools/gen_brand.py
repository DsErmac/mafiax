"""Boot splash, app icon and a stacked logo. Run after gen_ui.py (uses its layers)."""
from artlib import *


def boot_splash(w=1280, h=720):
    im = Image.open("assets/ui/bg_sky.png").convert("RGBA").resize((w, h), Image.LANCZOS)
    moon = Image.open("assets/ui/bg_moon.png").convert("RGBA").resize((300, 300), Image.LANCZOS)
    im.alpha_composite(moon, (w - 380, 40))
    far = Image.open("assets/ui/bg_city_far.png").convert("RGBA")
    far = far.resize((w, int(far.height * w / far.width)), Image.LANCZOS)
    im.alpha_composite(far, (0, h - far.height - 10))
    near = Image.open("assets/ui/bg_city_near.png").convert("RGBA")
    near = near.resize((w, int(near.height * w / near.width)), Image.LANCZOS)
    im.alpha_composite(near, (0, h - near.height + 40))
    # soft glow behind the logo
    glow = Canvas(w // 2, h // 2)
    glow.glow(w // 4, h // 4 - 20, 190, (255, 190, 90), 0.55)
    g = glow.out().resize((w, h), Image.LANCZOS)
    im.alpha_composite(g)
    logo = Image.open("assets/ui/logo.png").convert("RGBA")
    scale = 0.95
    logo = logo.resize((int(logo.width * scale), int(logo.height * scale)), Image.LANCZOS)
    im.alpha_composite(logo, ((w - logo.width) // 2, 150))
    # characters standing on the skyline
    for k, ci in enumerate((0, 3, 6, 1, 8)):
        sheet = Image.open(f"assets/sprites/char_{ci}.png")
        ch = sheet.crop((0, 0, 48, 64)).resize((96, 128), Image.LANCZOS)
        im.alpha_composite(ch, (w // 2 - 250 + k * 100, h - 150))
    c = Canvas(w, 60)
    c.text((w / 2, 30), "A game of lies, lights out and last words", 26, rgb("#cfc6ff"), stroke=2.5)
    t = c.out()
    im.alpha_composite(t, (0, 400))
    return im.convert("RGB")


def app_icon(size=256):
    c = Canvas(128, 128)
    c.vgrad((2, 2, 126, 126), rgb("#3a1c71"), rgb("#14093a"), r=26)
    c.glow(96, 34, 34, (255, 235, 170), 0.5)
    c.el(84, 22, 108, 46, rgb("#fff3c0"), outline=None)
    for (x, y) in ((20, 22), (38, 12), (62, 20), (30, 40)):
        c.el(x, y, x + 2.5, y + 2.5, rgb("#ffffff"), outline=None)
    # skyline
    for (x, w_, h_) in ((4, 22, 44), (26, 18, 60), (44, 26, 40), (70, 20, 56), (90, 34, 46)):
        c.rr(x, 128 - h_, x + w_, 130, 2, rgb("#241552"), outline=None)
        for wy in range(128 - h_ + 6, 120, 12):
            c.rr(x + 4, wy, x + 9, wy + 6, 1, rgb("#ffd24a"), outline=None)
    # fedora + X
    c.el(34, 34, 94, 52, rgb("#1a1a24"))
    c.rr(46, 14, 82, 42, 8, rgb("#1a1a24"))
    c.rr(46, 32, 82, 38, 2, rgb("#ff4f5e"), outline=None)
    c.text((64, 88), "X", 74, rgb("#ff4f5e"), stroke=4.5)
    c.rr(2, 2, 126, 126, 26, None, ow=3)
    img = c.out().resize((size, size), Image.LANCZOS)
    mask = Image.new("L", (size * 4, size * 4), 0)
    ImageDraw.Draw(mask).rounded_rectangle([0, 0, size * 4 - 1, size * 4 - 1], int(size * 4 * 28 / 128), fill=255)
    mask = mask.resize((size, size), Image.LANCZOS)
    out = Image.new("RGBA", (size, size), (0, 0, 0, 0))
    out.paste(img, (0, 0), mask)
    return out


def stacked_logo():
    w, h = 640, 560
    im = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    icon = app_icon(260)
    im.alpha_composite(icon, ((w - 260) // 2, 0))
    logo = Image.open("assets/ui/logo.png").convert("RGBA")
    lw = 600
    logo = logo.resize((lw, int(logo.height * lw / logo.width)), Image.LANCZOS)
    im.alpha_composite(logo, ((w - lw) // 2, 270))
    return im


def main():
    save(boot_splash(), "assets/ui/boot_splash.png")
    save(app_icon(256), "assets/ui/app_icon.png")
    save(stacked_logo(), "assets/ui/logo_stacked.png")


if __name__ == "__main__":
    main()
