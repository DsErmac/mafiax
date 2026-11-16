"""Writes the MafiaX Speakeasy Noir UI theme and its subdued variants."""
import colorsys
import os
import sys

INK = "#1a1033"
PANEL = "#2b2065"
PANEL_DARK = "#150d36"
PANEL_LIGHT = "#3b2f8a"

BTN = {
    "default": ("#5b4bd6", "#3b2fa0"),
    "primary": ("#ffc933", "#d9922b"),
    "secondary": ("#3aa0ff", "#1f6fc4"),
    "success": ("#47d16c", "#2a9c4a"),
    "danger": ("#ff4f5e", "#c42a3a"),
    "ghost": ("#3b2f8a", "#2a2068"),
}

# ---------------------------------------------------------------- style palettes
# Every purple-family hex above is hue/saturation-shifted; gold-family hexes are shifted to the accent.
# name: (label, body hue 0..360, body saturation scale, accent hue or None, accent saturation scale)
STYLES = {
    "classic": ("Speakeasy Noir", None, 1.0, None, 1.0),
    "noir": ("Slate Noir", 250, 0.10, 0, 0.0),
    "bloodmoon": ("Blood Moon", 350, 1.0, 22, 1.0),
    "ocean": ("Deep Ocean", 205, 1.0, 175, 0.7),
    "emerald": ("Emerald Casino", 150, 0.95, 45, 1.0),
    "sunset": ("Neon Sunset", 305, 1.0, 20, 1.0),
}
STYLE = os.environ.get("STYLE", "classic")
BODY = {"#1a1033", "#2b2065", "#150d36", "#3b2f8a", "#4a3aa8", "#5b4bd6", "#3b2fa0", "#2a2068", "#1f1750",
        "#6a5ad8", "#5547b8", "#8a7af0", "#8a82c8", "#b8b0f0", "#2a2450"}
ACCENT = {"#ffc933", "#d9922b", "#ffe27a", "#ffd54a", "#3a2a0a"}


def remap(h):
    if STYLE in STYLES:
        noir = {
            "#1a1033": "#0c0c10", "#2b2065": "#211a1d", "#150d36": "#111013",
            "#3b2f8a": "#35262a", "#4a3aa8": "#51313a", "#5b4bd6": "#632a38",
            "#3b2fa0": "#3b1924", "#2a2068": "#251b20", "#1f1750": "#181419",
            "#6a5ad8": "#80515a", "#5547b8": "#68434b", "#8a7af0": "#a27875",
            "#8a82c8": "#b7a6a1", "#b8b0f0": "#d5c6b3", "#2a2450": "#272024",
            "#ffc933": "#b68645", "#d9922b": "#76512d", "#ffe27a": "#d8b679",
            "#ffd54a": "#c99b5a", "#3a2a0a": "#332419", "#3aa0ff": "#5e7780",
            "#1f6fc4": "#344c56", "#47d16c": "#547b62", "#2a9c4a": "#345642",
            "#ff4f5e": "#a13a46", "#c42a3a": "#6e2530", "#6a5ad8": "#80515a",
        }
        base = noir.get(h.lower(), h.lower())
        accents = {
            "noir": {"#632a38": "#454247", "#3b1924": "#29272b", "#b68645": "#a99572"},
            "bloodmoon": {"#632a38": "#71303b", "#3b1924": "#481921", "#b68645": "#bb8250"},
            "ocean": {"#632a38": "#345761", "#3b1924": "#223a42", "#b68645": "#a08b61"},
            "emerald": {"#632a38": "#3c5c4d", "#3b1924": "#263b32", "#b68645": "#ae9560"},
            "sunset": {"#632a38": "#704251", "#3b1924": "#452a34", "#b68645": "#c08b5e"},
        }
        return accents.get(STYLE, {}).get(base, base)
    _, bh, bs, ah, as_ = STYLES[STYLE]
    h = h.lower()
    if h in BODY and bh is not None:
        target, sat = bh, bs
    elif h in ACCENT and ah is not None:
        target, sat = ah, as_
    else:
        return h
    r, g, b = (int(h[i:i + 2], 16) / 255 for i in (1, 3, 5))
    hh, ll, ss = colorsys.rgb_to_hls(r, g, b)
    r, g, b = colorsys.hls_to_rgb(target / 360.0, ll, min(1.0, ss * sat))
    return "#%02x%02x%02x" % (round(r * 255), round(g * 255), round(b * 255))


out = []
sub = []
n = [0]


def col(h, a=1.0):
    h = remap("#" + h.lstrip("#")).lstrip("#")
    r, g, b = (int(h[i:i + 2], 16) / 255 for i in (0, 2, 4))
    return f"Color({r:.3f}, {g:.3f}, {b:.3f}, {a})"


def lighten(h, f):
    h = remap("#" + h.lstrip("#")).lstrip("#")
    c = [int(h[i:i + 2], 16) for i in (0, 2, 4)]
    return "#%02x%02x%02x" % tuple(min(255, int(v + (255 - v) * f)) for v in c)


def box(bg, border=INK, bw=3, radius=16, shadow=None, shadow_off=(0, 0), margin=(16, 10, 16, 10), alpha=1.0,
        shadow_size=1, extra=""):
    n[0] += 1
    sid = f"sb{n[0]}"
    lines = [f'[sub_resource type="StyleBoxFlat" id="{sid}"]', f"bg_color = {col(bg, alpha)}"]
    if bw:
        lines.append(f"border_width_left = {bw}\nborder_width_top = {bw}\nborder_width_right = {bw}\nborder_width_bottom = {bw}")
        lines.append(f"border_color = {col(border)}")
    lines.append(f"corner_radius_top_left = {radius}\ncorner_radius_top_right = {radius}\ncorner_radius_bottom_right = {radius}\ncorner_radius_bottom_left = {radius}")
    lines.append("corner_detail = 10\nanti_aliasing = true")
    if shadow:
        lines.append(f"shadow_color = {col(shadow[0], shadow[1])}\nshadow_size = {shadow_size}\nshadow_offset = Vector2({shadow_off[0]}, {shadow_off[1]})")
    l, t, r, b = margin
    lines.append(f"content_margin_left = {l}\ncontent_margin_top = {t}\ncontent_margin_right = {r}\ncontent_margin_bottom = {b}")
    if extra:
        lines.append(extra)
    sub.append("\n".join(lines) + "\n")
    return sid


def empty():
    n[0] += 1
    sid = f"sb{n[0]}"
    sub.append(f'[sub_resource type="StyleBoxEmpty" id="{sid}"]\n')
    return sid


items = []  # (type, kind, name, value)


def style(t, name, sid):
    items.append((t, "style", name, f'SubResource("{sid}")'))


def color(t, name, c, a=1.0):
    items.append((t, "color", name, col(c, a)))


def const(t, name, v):
    items.append((t, "constant", name, str(v)))


def fsize(t, name, v):
    items.append((t, "font_size", name, str(v)))


def variation(t, base):
    items.append((t, "variation", "", base))


# ---------------------------------------------------------------- buttons
def button_set(tname, base, fs=24, base_type="Button"):
    top, bottom = BTN[base]
    if tname != base_type:
        variation(tname, base_type)
    style(tname, "normal", box(top, shadow=(bottom, 1.0), shadow_off=(0, 6), margin=(24, 12, 24, 14)))
    style(tname, "hover", box(lighten(top, 0.18), shadow=(bottom, 1.0), shadow_off=(0, 6), margin=(24, 12, 24, 14)))
    style(tname, "pressed", box(lighten(top, -0.0), shadow=(bottom, 1.0), shadow_off=(0, 2), margin=(24, 16, 24, 10)))
    style(tname, "disabled", box("#6a6a86", shadow=("#4a4a66", 1.0), shadow_off=(0, 4), margin=(24, 12, 24, 14)))
    style(tname, "focus", box("#ffffff", bw=3, border="#ffffff", radius=18, alpha=0.0, margin=(24, 12, 24, 14)))
    color(tname, "font_color", "#ffffff")
    color(tname, "font_hover_color", "#ffffff")
    color(tname, "font_pressed_color", "#ffffff")
    color(tname, "font_focus_color", "#ffffff")
    color(tname, "font_disabled_color", "#c4c4d8")
    color(tname, "font_outline_color", INK)
    const(tname, "outline_size", 6)
    fsize(tname, "font_size", fs)


button_set("Button", "default")
button_set("PrimaryButton", "primary", 28)
button_set("SecondaryButton", "secondary")
button_set("SuccessButton", "success", 28)
button_set("DangerButton", "danger")
button_set("GhostButton", "ghost", 22)

# small round icon-ish button
variation("IconButton", "Button")
style("IconButton", "normal", box("#3b2f8a", shadow=("#2a2068", 1.0), shadow_off=(0, 5), margin=(10, 8, 10, 12), radius=18))
style("IconButton", "hover", box("#5b4bd6", shadow=("#3b2fa0", 1.0), shadow_off=(0, 5), margin=(10, 8, 10, 12), radius=18))
style("IconButton", "pressed", box("#5b4bd6", shadow=("#3b2fa0", 1.0), shadow_off=(0, 1), margin=(10, 12, 10, 8), radius=18))
style("IconButton", "disabled", box("#4a4a66", shadow=("#33334a", 1.0), shadow_off=(0, 3), margin=(10, 8, 10, 12), radius=18))
style("IconButton", "focus", box("#ffffff", bw=3, border="#ffffff", radius=18, alpha=0.0, margin=(10, 8, 10, 12)))

# a selectable "player card" button used by the vote list
variation("CardButton", "Button")
style("CardButton", "normal", box("#3b2f8a", shadow=("#1f1750", 1.0), shadow_off=(0, 5), margin=(14, 8, 14, 12), radius=18))
style("CardButton", "hover", box("#5547b8", shadow=("#1f1750", 1.0), shadow_off=(0, 5), margin=(14, 8, 14, 12), radius=18))
style("CardButton", "pressed", box("#ffc933", shadow=("#d9922b", 1.0), shadow_off=(0, 1), margin=(14, 12, 14, 8), radius=18))
style("CardButton", "disabled", box("#4a4a66", shadow=("#33334a", 1.0), shadow_off=(0, 3), margin=(14, 8, 14, 12), radius=18))
style("CardButton", "focus", box("#ffffff", bw=3, border="#ffffff", radius=18, alpha=0.0, margin=(14, 8, 14, 12)))
color("CardButton", "font_color", "#ffffff")
color("CardButton", "font_pressed_color", INK)
const("CardButton", "outline_size", 5)
color("CardButton", "font_outline_color", INK)
fsize("CardButton", "font_size", 22)

# ---------------------------------------------------------------- panels
style("Panel", "panel", box(PANEL, bw=4, radius=22, shadow=("#000000", 0.35), shadow_off=(0, 8), shadow_size=10, margin=(18, 14, 18, 14), alpha=0.96))
style("PanelContainer", "panel", box(PANEL, bw=4, radius=22, shadow=("#000000", 0.35), shadow_off=(0, 8), shadow_size=10, margin=(20, 16, 20, 16), alpha=0.96))
variation("DarkPanel", "PanelContainer")
style("DarkPanel", "panel", box(PANEL_DARK, bw=3, border="#4a3aa8", radius=18, shadow=("#000000", 0.3), shadow_off=(0, 6), shadow_size=8, margin=(14, 10, 14, 10), alpha=0.88))
variation("CardPanel", "PanelContainer")
style("CardPanel", "panel", box(PANEL_LIGHT, bw=3, radius=18, shadow=("#1f1750", 1.0), shadow_off=(0, 5), margin=(14, 10, 14, 14)))
variation("PillPanel", "PanelContainer")
style("PillPanel", "panel", box(PANEL_DARK, bw=3, border="#6a5ad8", radius=28, shadow=("#000000", 0.35), shadow_off=(0, 4), shadow_size=6, margin=(18, 6, 18, 8), alpha=0.9))
variation("ToastPanel", "PanelContainer")
style("ToastPanel", "panel", box("#2b2065", bw=3, border="#ffc933", radius=20, shadow=("#000000", 0.4), shadow_off=(0, 5), shadow_size=8, margin=(16, 10, 18, 10), alpha=0.97))
variation("HeaderPanel", "PanelContainer")
style("HeaderPanel", "panel", box("#ffc933", bw=3, radius=16, shadow=("#d9922b", 1.0), shadow_off=(0, 4), margin=(18, 4, 18, 8)))
variation("GoldPanel", "PanelContainer")
style("GoldPanel", "panel", box("#3a2a0a", bw=4, border="#ffc933", radius=24, shadow=("#000000", 0.4), shadow_off=(0, 8), shadow_size=12, margin=(22, 18, 22, 18), alpha=0.95))
variation("TransparentPanel", "PanelContainer")
style("TransparentPanel", "panel", empty())

# ---------------------------------------------------------------- text
color("Label", "font_color", "#ffffff")
color("Label", "font_outline_color", INK)
const("Label", "outline_size", 5)
fsize("Label", "font_size", 22)
for name, size, outline in (("HeaderLabel", 40, 8), ("TitleLabel", 30, 6), ("BigLabel", 64, 10), ("SmallLabel", 17, 4)):
    variation(name, "Label")
    fsize(name, "font_size", size)
    const(name, "outline_size", outline)
variation("MutedLabel", "Label")
color("MutedLabel", "font_color", "#b8b0f0")
const("MutedLabel", "outline_size", 3)
fsize("MutedLabel", "font_size", 18)
variation("DarkLabel", "Label")
color("DarkLabel", "font_color", INK)
const("DarkLabel", "outline_size", 0)
variation("GoldLabel", "Label")
color("GoldLabel", "font_color", "#ffd54a")
fsize("GoldLabel", "font_size", 28)
color("RichTextLabel", "default_color", "#ffffff")
color("RichTextLabel", "font_outline_color", INK)
const("RichTextLabel", "outline_size", 3)
fsize("RichTextLabel", "normal_font_size", 19)
fsize("RichTextLabel", "bold_font_size", 19)
style("RichTextLabel", "normal", empty())

# ---------------------------------------------------------------- inputs
for t in ("LineEdit", "TextEdit"):
    style(t, "normal", box(PANEL_DARK, border="#6a5ad8", bw=3, radius=14, margin=(16, 10, 16, 10)))
    style(t, "focus", box(PANEL_DARK, border="#ffc933", bw=4, radius=14, margin=(16, 10, 16, 10)))
    style(t, "read_only", box("#2a2450", border="#4a3aa8", bw=3, radius=14, margin=(16, 10, 16, 10)))
    color(t, "font_color", "#ffffff")
    color(t, "font_placeholder_color", "#8a82c8")
    color(t, "caret_color", "#ffc933")
    color(t, "selection_color", "#5b4bd6")
    fsize(t, "font_size", 22)

style("OptionButton", "normal", box("#3b2f8a", shadow=("#2a2068", 1.0), shadow_off=(0, 5), margin=(16, 8, 16, 12), radius=14))
style("OptionButton", "hover", box("#5547b8", shadow=("#2a2068", 1.0), shadow_off=(0, 5), margin=(16, 8, 16, 12), radius=14))
style("OptionButton", "pressed", box("#5547b8", shadow=("#2a2068", 1.0), shadow_off=(0, 1), margin=(16, 12, 16, 8), radius=14))
style("OptionButton", "focus", box("#ffffff", bw=3, border="#ffffff", radius=14, alpha=0.0))
color("OptionButton", "font_color", "#ffffff")
color("OptionButton", "font_outline_color", INK)
const("OptionButton", "outline_size", 4)
fsize("OptionButton", "font_size", 21)
style("PopupMenu", "panel", box(PANEL_DARK, border="#6a5ad8", bw=3, radius=14, margin=(8, 8, 8, 8)))
style("PopupMenu", "hover", box("#5b4bd6", bw=0, radius=10, margin=(8, 4, 8, 4)))
color("PopupMenu", "font_color", "#ffffff")
color("PopupMenu", "font_hover_color", "#ffffff")
fsize("PopupMenu", "font_size", 20)

style("ItemList", "panel", box(PANEL_DARK, border="#4a3aa8", bw=3, radius=14, margin=(8, 8, 8, 8)))
style("ItemList", "focus", empty())
style("ItemList", "selected", box("#ffc933", bw=0, radius=10, margin=(8, 4, 8, 4)))
style("ItemList", "selected_focus", box("#ffc933", bw=0, radius=10, margin=(8, 4, 8, 4)))
style("ItemList", "hovered", box("#4a3aa8", bw=0, radius=10, margin=(8, 4, 8, 4)))
color("ItemList", "font_color", "#ffffff")
color("ItemList", "font_selected_color", INK)
color("ItemList", "font_hovered_color", "#ffffff")
fsize("ItemList", "font_size", 21)
const("ItemList", "v_separation", 6)

for t in ("CheckBox", "CheckButton"):
    color(t, "font_color", "#ffffff")
    color(t, "font_outline_color", INK)
    const(t, "outline_size", 4)
    fsize(t, "font_size", 21)

style("HSlider", "slider", box("#150d36", border="#4a3aa8", bw=3, radius=10, margin=(0, 0, 0, 0), extra="content_margin_top = 8.0\ncontent_margin_bottom = 8.0"))
style("HSlider", "grabber_area", box("#ffc933", border=INK, bw=3, radius=10, margin=(0, 0, 0, 0)))
style("HSlider", "grabber_area_highlight", box("#ffe27a", border=INK, bw=3, radius=10, margin=(0, 0, 0, 0)))
const("HSlider", "center_grabber", 0)
items.append(("HSlider", "icon", "grabber", 'ExtResource("grab")'))
items.append(("HSlider", "icon", "grabber_highlight", 'ExtResource("grab")'))
items.append(("HSlider", "icon", "grabber_disabled", 'ExtResource("grab")'))

style("ProgressBar", "background", box("#150d36", border=INK, bw=4, radius=16, margin=(0, 0, 0, 0)))
style("ProgressBar", "fill", box("#ffc933", border=INK, bw=0, radius=12, margin=(0, 0, 0, 0)))
color("ProgressBar", "font_color", "#ffffff")
color("ProgressBar", "font_outline_color", INK)
const("ProgressBar", "outline_size", 4)
fsize("ProgressBar", "font_size", 18)
variation("TimerBar", "ProgressBar")
style("TimerBar", "fill", box("#47d16c", border=INK, bw=0, radius=10, margin=(0, 0, 0, 0)))

style("TabContainer", "panel", box(PANEL, border=INK, bw=4, radius=20, margin=(16, 14, 16, 14), alpha=0.95))
style("TabContainer", "tab_selected", box("#ffc933", border=INK, bw=3, radius=14, margin=(22, 8, 22, 8)))
style("TabContainer", "tab_unselected", box("#3b2f8a", border=INK, bw=3, radius=14, margin=(22, 8, 22, 8)))
style("TabContainer", "tab_hovered", box("#5547b8", border=INK, bw=3, radius=14, margin=(22, 8, 22, 8)))
style("TabContainer", "tab_disabled", box("#4a4a66", border=INK, bw=3, radius=14, margin=(22, 8, 22, 8)))
color("TabContainer", "font_selected_color", INK)
color("TabContainer", "font_unselected_color", "#ffffff")
color("TabContainer", "font_hovered_color", "#ffffff")
color("TabContainer", "font_outline_color", INK)
const("TabContainer", "outline_size", 0)
fsize("TabContainer", "font_size", 22)
const("TabContainer", "side_margin", 12)

style("VScrollBar", "scroll", box("#150d36", bw=0, radius=8, margin=(4, 0, 4, 0)))
style("VScrollBar", "grabber", box("#6a5ad8", bw=0, radius=8, margin=(4, 0, 4, 0)))
style("VScrollBar", "grabber_highlight", box("#8a7af0", bw=0, radius=8, margin=(4, 0, 4, 0)))
style("VScrollBar", "grabber_pressed", box("#ffc933", bw=0, radius=8, margin=(4, 0, 4, 0)))
style("TooltipPanel", "panel", box(PANEL_DARK, border="#ffc933", bw=3, radius=12, margin=(12, 8, 12, 8)))
color("TooltipLabel", "font_color", "#ffffff")
fsize("TooltipLabel", "font_size", 18)
style("HSeparator", "separator", box("#4a3aa8", bw=0, radius=3, margin=(0, 0, 0, 0), extra="content_margin_top = 4.0"))
const("HSeparator", "separation", 6)


def main():
    head = ['[gd_resource type="Theme" load_steps=%d format=3]\n' % (len(sub) + 3),
            '[ext_resource type="FontFile" path="res://assets/fonts/LiberationSans-Bold.ttf" id="font"]',
            '[ext_resource type="Texture2D" path="res://assets/ui/slider_grab.png" id="grab"]\n']
    body = ["[resource]", 'default_font = ExtResource("font")', "default_font_size = 22"]
    for t, kind, name, value in items:
        if kind == "variation":
            body.append(f'{t}/base_type = &"{value}"')
        elif kind == "style":
            body.append(f"{t}/styles/{name} = {value}")
        elif kind == "color":
            body.append(f"{t}/colors/{name} = {value}")
        elif kind == "constant":
            body.append(f"{t}/constants/{name} = {value}")
        elif kind == "icon":
            body.append(f"{t}/icons/{name} = {value}")
        elif kind == "font_size":
            body.append(f"{t}/font_sizes/{name} = {value}")
    os.makedirs("resources/ui", exist_ok=True)
    path = "resources/ui/mafiax_theme.tres" if STYLE == "classic" else f"resources/ui/theme_{STYLE}.tres"
    with open(path, "w") as f:
        f.write("\n".join(head) + "\n" + "\n".join(sub) + "\n" + "\n".join(body) + "\n")
    print("wrote", path, "with", len(sub), "styleboxes")


if __name__ == "__main__":
    if len(sys.argv) > 1 and sys.argv[1] == "all":
        import subprocess
        for k in STYLES:
            subprocess.run([sys.executable, __file__], env={**os.environ, "STYLE": k}, check=True)
    else:
        main()
