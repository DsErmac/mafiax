"""Install generated noir buildings, props, and ground into existing town paths."""
from pathlib import Path
import shutil
from PIL import Image, ImageOps

ROOT = Path(__file__).resolve().parents[1]
SOURCE = ROOT / "art/noir_sources"
GENERATED = Path("/home/sardorbekkmv/.codex/generated_images/01a1885a-dfba-7512-aa5f-2023c082bdfd")
ATLASES = {
    "town_houses.png": "exec-971780cf-56ca-47a1-8c97-df0f1ee2a832.png",
    "town_props.png": "exec-3cf14fff-a75a-411f-96fe-217369d0f129.png",
    "town_ground.png": "exec-e2a94ca3-ca65-41ba-8f9b-61d77965f95f.png",
    "town_trapdoor.png": "exec-7e5d95e9-1fbe-49b2-9f77-261352bee096.png",
    "town_house_glow.png": "exec-83e5a8d0-adf1-4283-82a9-039b777cd4d8.png",
}
PROP_NAMES = [
    "lamp", None, "bench", "barrel",
    "tree_0", "tree_1", "bush", "flowers",
    "fountain", "gallows", "hideout", "rock",
]


def fit_sprite(cell: Image.Image, path: Path, size: tuple[int, int]) -> None:
    cell = cell.convert("RGBA")
    bounds = cell.getbbox()
    if bounds:
        cell = cell.crop(bounds)
    cell.thumbnail((size[0] - 4, size[1] - 4), Image.Resampling.LANCZOS)
    out = Image.new("RGBA", size)
    out.alpha_composite(cell, ((size[0] - cell.width) // 2, size[1] - cell.height))
    out.save(path)


def main() -> None:
    SOURCE.mkdir(parents=True, exist_ok=True)
    for name, generated_name in ATLASES.items():
        master = SOURCE / name
        if not master.exists():
            shutil.copy2(GENERATED / generated_name, master)
    with Image.open(SOURCE / "town_houses.png") as atlas:
        cw, ch = atlas.width / 5, atlas.height / 2
        for i in range(10):
            x, y = i % 5, i // 5
            cell = atlas.crop((round(x * cw) + 4, round(y * ch) + 4, round((x + 1) * cw) - 4, round((y + 1) * ch) - 4))
            fit_sprite(cell, ROOT / f"assets/sprites/house_{i}.png", (128, 128))
    with Image.open(SOURCE / "town_props.png") as atlas:
        cw, ch = atlas.width / 4, atlas.height / 3
        for i, name in enumerate(PROP_NAMES):
            if name is None:
                continue
            path = ROOT / f"assets/sprites/{name}.png"
            with Image.open(path) as existing:
                size = existing.size
            x, y = i % 4, i // 4
            cell = atlas.crop((round(x * cw) + 5, round(y * ch) + 5, round((x + 1) * cw) - 5, round((y + 1) * ch) - 5))
            fit_sprite(cell, path, size)
    with Image.open(SOURCE / "town_ground.png") as atlas:
        cw, ch = atlas.width // 2, atlas.height // 2
        # Avoid the black dividers between generated texture cells.
        grass = atlas.crop((8, 8, cw - 18, ch - 40))
        road = atlas.crop((cw + 18, 8, atlas.width - 8, ch - 40))
        plaza = atlas.crop((8, ch + 18, cw - 18, atlas.height - 8))
        ImageOps.fit(grass, (128, 128), method=Image.Resampling.LANCZOS).save(ROOT / "assets/sprites/grass.png")
        ImageOps.fit(road, (128, 64), method=Image.Resampling.LANCZOS).save(ROOT / "assets/sprites/road_h.png")
        ImageOps.fit(road, (64, 128), method=Image.Resampling.LANCZOS).save(ROOT / "assets/sprites/road_v.png")
        ImageOps.fit(plaza, (300, 300), method=Image.Resampling.LANCZOS).save(ROOT / "assets/sprites/plaza.png")
    with Image.open(SOURCE / "town_trapdoor.png") as image:
        fit_sprite(image, ROOT / "assets/sprites/trapdoor.png", (40, 10))
    with Image.open(SOURCE / "town_house_glow.png") as image:
        fit_sprite(image, ROOT / "assets/sprites/house_glow.png", (128, 128))


if __name__ == "__main__":
    main()
