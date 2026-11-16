"""Reinstall and gently relight the painted town without changing its geometry.

The modular source atlases in art/noir_sources remain the single source of
truth. Re-running this script is deterministic, so brightness never compounds.
Requires Pillow (also used by install_noir_town.py).
"""

from pathlib import Path

from PIL import Image, ImageEnhance

from install_noir_town import main as install_original_town


ROOT = Path(__file__).resolve().parents[1]
NAMES = [
    "grass", "road_h", "road_v", "plaza", "tree_0", "tree_1",
    "bush", "flowers", "bench", "barrel", "rock", "fountain",
    "gallows", "hideout", "lamp", "fence", "trapdoor",
] + [f"house_{i}" for i in range(10)]
GAMMA = 0.78


def main() -> None:
    install_original_town()
    lut = [round(255 * ((value / 255) ** GAMMA)) for value in range(256)]
    for name in NAMES:
        path = ROOT / "assets/sprites" / f"{name}.png"
        with Image.open(path) as source:
            image = source.convert("RGBA")
        alpha = image.getchannel("A")
        color = Image.merge("RGB", image.split()[:3]).point(lut * 3)
        color = ImageEnhance.Color(color).enhance(1.04)
        graded = color.convert("RGBA")
        graded.putalpha(alpha)
        graded.save(path)
    print(f"Relit {len(NAMES)} painted town assets with gamma {GAMMA}")


if __name__ == "__main__":
    main()
