"""Install generated app, splash, and remaining small UI graphics."""
from pathlib import Path
import shutil
from PIL import Image, ImageOps

ROOT = Path(__file__).resolve().parents[1]
SOURCE = ROOT / "art/noir_sources"
GENERATED = Path("/home/sardorbekkmv/.codex/generated_images/01a1885a-dfba-7512-aa5f-2023c082bdfd")
FILES = {
    "app_icon_noir.png": "exec-d40811e0-7537-4fd4-ac42-f95f0671f547.png",
    "boot_splash_noir.png": "exec-1588c09e-c89e-4fd0-be88-0cd28520a6da.png",
    "ui_misc_atlas.png": "exec-e0bd7e5e-4592-47bd-839a-62c098fab17f.png",
    "vfx_atlas.png": "exec-a411d358-821e-4df5-835f-0c07883c49ab.png",
    "vignette_noir.png": "exec-6f90e2ba-c64d-4fd2-b661-3fa9d9854226.png",
}
TARGETS = [
    ("ui/badge_on.png", (72, 72)),
    ("ui/badge_off.png", (72, 72)),
    ("ui/slider_grab.png", (40, 40)),
    ("ui/spinner.png", (96, 96)),
    ("ui/icon_copy.png", (64, 64)),
]


def main() -> None:
    SOURCE.mkdir(parents=True, exist_ok=True)
    for name, generated_name in FILES.items():
        master = SOURCE / name
        if not master.exists():
            shutil.copy2(GENERATED / generated_name, master)
    with Image.open(SOURCE / "app_icon_noir.png") as image:
        ImageOps.fit(image.convert("RGB"), (256, 256), method=Image.Resampling.LANCZOS).save(ROOT / "assets/ui/app_icon.png")
    with Image.open(SOURCE / "boot_splash_noir.png") as image:
        ImageOps.fit(image.convert("RGB"), (1280, 720), method=Image.Resampling.LANCZOS).save(ROOT / "assets/ui/boot_splash.png")
    with Image.open(SOURCE / "vignette_noir.png") as image:
        ImageOps.fit(image.convert("RGBA"), (1920, 1080), method=Image.Resampling.LANCZOS).save(ROOT / "assets/ui/vignette.png")
    with Image.open(SOURCE / "ui_misc_atlas.png") as atlas:
        atlas = atlas.convert("RGBA")
        cw, ch = atlas.width / 3, atlas.height / 2
        for i, (name, size) in enumerate(TARGETS):
            x, y = i % 3, i // 3
            cell = atlas.crop((round(x * cw) + 5, round(y * ch) + 5, round((x + 1) * cw) - 5, round((y + 1) * ch) - 5))
            bounds = cell.getbbox()
            if bounds:
                cell = cell.crop(bounds)
            cell.thumbnail((size[0] - 4, size[1] - 4), Image.Resampling.LANCZOS)
            out = Image.new("RGBA", size)
            out.alpha_composite(cell, ((size[0] - cell.width) // 2, (size[1] - cell.height) // 2))
            out.save(ROOT / f"assets/{name}")
    with Image.open(SOURCE / "vfx_atlas.png") as atlas:
        atlas = atlas.convert("RGBA")
        cw, ch = atlas.width / 2, atlas.height / 2
        for i, name, size in ((1, "dot", (16, 16)), (2, "light", (256, 256))):
            x, y = i % 2, i // 2
            cell = atlas.crop((round(x * cw) + 4, round(y * ch) + 4, round((x + 1) * cw) - 4, round((y + 1) * ch) - 4))
            bounds = cell.getbbox()
            if bounds:
                cell = cell.crop(bounds)
            cell.thumbnail((size[0], size[1]), Image.Resampling.LANCZOS)
            out = Image.new("RGBA", size)
            out.alpha_composite(cell, ((size[0] - cell.width) // 2, (size[1] - cell.height) // 2))
            out.save(ROOT / f"assets/vfx/{name}.png")


if __name__ == "__main__":
    main()
