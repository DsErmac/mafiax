"""Install the first generated noir art set from docs/noir-assets.json.

Keeps full resolution masters in art/noir_sources and fits runtime images to
the dimensions already expected by the Godot scenes.
"""
import json
import shutil
from pathlib import Path
from PIL import Image, ImageOps

ROOT = Path(__file__).resolve().parents[1]
SOURCE = ROOT / "art/noir_sources"
ASSETS = ROOT / "assets"


def fit(source: Path, destination: Path, size: tuple[int, int]) -> None:
    with Image.open(source) as im:
        im = im.convert("RGBA")
        im.thumbnail(size, Image.Resampling.LANCZOS)
        out = Image.new("RGBA", size)
        out.alpha_composite(im, ((size[0] - im.width) // 2, (size[1] - im.height) // 2))
        out.save(destination)


def install() -> None:
    SOURCE.mkdir(parents=True, exist_ok=True)
    (SOURCE / ".gdignore").touch()
    records = json.loads((ROOT / "docs/noir-assets.json").read_text())["assets"]
    for record in records:
        name = record["name"]
        source = Path(record["source"])
        master = SOURCE / f"{name}.png"
        if source.is_file() and not master.is_file():
            shutil.copy2(source, master)
        if not master.is_file():
            raise FileNotFoundError(f"No master for {name}: {source}")
    for role in ("citizen", "mafia", "detective", "doctor", "jester"):
        fit(SOURCE / f"{role}.png", ASSETS / f"ui/portrait_{role}.png", (256, 256))
    with Image.open(SOURCE / "logo_noir.png") as im:
        bounds = im.convert("RGBA").getbbox()
        if bounds:
            im.crop(bounds).save(SOURCE / "logo_noir_trimmed.png")
    fit(SOURCE / "logo_noir_trimmed.png", ASSETS / "ui/logo.png", (760, 260))
    with Image.open(SOURCE / "menu_noir.png") as im:
        ImageOps.fit(im.convert("RGB"), (1920, 1080), method=Image.Resampling.LANCZOS).save(ASSETS / "ui/bg_noir_town.png")
    with Image.open(SOURCE / "button_noir.png") as im:
        bounds = im.convert("RGBA").getbbox()
        if bounds:
            im.crop(bounds).save(SOURCE / "button_noir_trimmed.png")
    fit(SOURCE / "button_noir_trimmed.png", ASSETS / "ui/button_noir.png", (384, 128))


if __name__ == "__main__":
    install()
