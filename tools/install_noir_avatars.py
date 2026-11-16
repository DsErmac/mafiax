"""Install ten newly generated 1930s character portraits as player avatars."""
from pathlib import Path
import shutil
from PIL import Image, ImageOps

ROOT = Path(__file__).resolve().parents[1]
MASTER = ROOT / "art/noir_sources/avatar_atlas.png"
GENERATED = Path("/home/sardorbekkmv/.codex/generated_images/01a1885a-dfba-7512-aa5f-2023c082bdfd/exec-b83e0de9-218f-4eb3-8918-f5b675a6c1e2.png")


def main() -> None:
    MASTER.parent.mkdir(parents=True, exist_ok=True)
    if not MASTER.exists():
        shutil.copy2(GENERATED, MASTER)
    with Image.open(MASTER) as atlas:
        cell_w, cell_h = atlas.width / 5, atlas.height / 2
        for i in range(10):
            col, row = i % 5, i // 5
            x0, y0 = round(col * cell_w), round(row * cell_h)
            x1, y1 = round((col + 1) * cell_w), round((row + 1) * cell_h)
            # The generated contact sheet has black gutter lines at cell edges.
            portrait = atlas.crop((x0 + 5, y0 + 5, x1 - 5, y1 - 5))
            portrait = ImageOps.fit(portrait.convert("RGB"), (256, 256), method=Image.Resampling.LANCZOS)
            portrait.save(ROOT / f"assets/ui/avatar_{i}.png")


if __name__ == "__main__":
    main()
