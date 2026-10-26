"""Tiny supersampling drawing helpers for the generated placeholder-quality art."""
import math
import random
from PIL import Image, ImageDraw, ImageFilter, ImageFont

S = 4                      # supersampling factor
OUT = (26, 16, 51, 255)    # shared dark-indigo outline colour
FONT_BOLD = "/usr/share/fonts/truetype/liberation/LiberationSans-Bold.ttf"


def rgb(h, a=255):
    h = h.lstrip("#")
    return (int(h[0:2], 16), int(h[2:4], 16), int(h[4:6], 16), a)


def shade(c, f):
    """f>1 lighter, f<1 darker."""
    if f >= 1:
        return tuple(int(c[i] + (255 - c[i]) * (f - 1)) for i in range(3)) + (c[3] if len(c) > 3 else 255,)
    return tuple(int(c[i] * f) for i in range(3)) + (c[3] if len(c) > 3 else 255,)


class Canvas:
    def __init__(self, w, h, bg=(0, 0, 0, 0)):
        self.w, self.h = w, h
        self.im = Image.new("RGBA", (w * S, h * S), bg)
        self.d = ImageDraw.Draw(self.im)

    def _b(self, box):
        return [v * S for v in box]

    def rr(self, x0, y0, x1, y1, r, fill, outline=OUT, ow=1.5):
        self.d.rounded_rectangle(self._b((x0, y0, x1, y1)), r * S, fill=fill,
                                 outline=outline if outline else None, width=int(ow * S) if outline else 0)

    def el(self, x0, y0, x1, y1, fill, outline=OUT, ow=1.5):
        self.d.ellipse(self._b((x0, y0, x1, y1)), fill=fill,
                       outline=outline if outline else None, width=int(ow * S) if outline else 0)

    def poly(self, pts, fill, outline=OUT, ow=1.5):
        p = [(x * S, y * S) for x, y in pts]
        self.d.polygon(p, fill=fill)
        if outline:
            self.d.line(p + [p[0]], fill=outline, width=int(ow * S), joint="curve")

    def line(self, pts, fill, w=1.5):
        self.d.line([(x * S, y * S) for x, y in pts], fill=fill, width=int(w * S), joint="curve")

    def arc(self, box, a0, a1, fill, w=1.5):
        self.d.arc(self._b(box), a0, a1, fill=fill, width=int(w * S))

    def text(self, xy, s, size, fill, anchor="mm", stroke=0, stroke_fill=OUT, font=FONT_BOLD):
        f = ImageFont.truetype(font, int(size * S))
        self.d.text((xy[0] * S, xy[1] * S), s, font=f, fill=fill, anchor=anchor,
                    stroke_width=int(stroke * S), stroke_fill=stroke_fill)

    def vgrad(self, box, c0, c1, shape="rect", r=0):
        """Fill a rounded-rect / ellipse with a vertical gradient (no outline)."""
        x0, y0, x1, y1 = [int(v * S) for v in box]
        mask = Image.new("L", self.im.size, 0)
        md = ImageDraw.Draw(mask)
        if shape == "ellipse":
            md.ellipse([x0, y0, x1, y1], fill=255)
        else:
            md.rounded_rectangle([x0, y0, x1, y1], r * S, fill=255)
        grad = Image.new("RGBA", self.im.size, (0, 0, 0, 0))
        gd = ImageDraw.Draw(grad)
        for y in range(y0, y1 + 1):
            t = (y - y0) / max(1, y1 - y0)
            col = tuple(int(c0[i] + (c1[i] - c0[i]) * t) for i in range(4))
            gd.line([(x0, y), (x1, y)], fill=col)
        self.im.paste(grad, (0, 0), mask)
        self.d = ImageDraw.Draw(self.im)

    def glow(self, cx, cy, r, color, strength=1.0):
        """Soft radial glow (additive-looking, for lamps and windows)."""
        size = int(r * 2 * S)
        g = Image.new("RGBA", (size, size), (0, 0, 0, 0))
        px = g.load()
        for y in range(size):
            for x in range(size):
                d = math.hypot(x - size / 2, y - size / 2) / (size / 2)
                if d < 1:
                    a = (1 - d) ** 2 * strength
                    px[x, y] = (color[0], color[1], color[2], int(255 * a))
        self.im.alpha_composite(g, (int((cx - r) * S), int((cy - r) * S)))
        self.d = ImageDraw.Draw(self.im)

    def out(self):
        return self.im.resize((self.w, self.h), Image.LANCZOS)


def save(img, path):
    img.save(path)
    print("wrote", path)


def vertical_gradient(w, h, c0, c1):
    im = Image.new("RGBA", (w, h))
    d = ImageDraw.Draw(im)
    for y in range(h):
        t = y / max(1, h - 1)
        d.line([(0, y), (w, y)], fill=tuple(int(c0[i] + (c1[i] - c0[i]) * t) for i in range(4)))
    return im


def noise_tile(w, h, base, specks, seed, count=120, size=(1, 3)):
    """Seamless-ish speckled tile: draws wrapped specks."""
    rnd = random.Random(seed)
    im = Image.new("RGBA", (w, h), base)
    d = ImageDraw.Draw(im)
    for _ in range(count):
        x, y = rnd.randrange(w), rnd.randrange(h)
        c = rnd.choice(specks)
        sz = rnd.randint(*size)
        for ox in (-w, 0, w):
            for oy in (-h, 0, h):
                d.ellipse([x + ox, y + oy, x + ox + sz, y + oy + sz], fill=c)
    return im
