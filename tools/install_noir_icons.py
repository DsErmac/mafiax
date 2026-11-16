"""Cut the generated 6x6 pictogram atlas into the game's 64px UI icons."""
from pathlib import Path
import shutil
from PIL import Image

ROOT = Path(__file__).resolve().parents[1]
MASTER = ROOT / "art/noir_sources/icons_atlas.png"
GENERATED = Path("/home/sardorbekkmv/.codex/generated_images/01a1885a-dfba-7512-aa5f-2023c082bdfd/exec-2b680402-923b-4f16-8829-1942c43b49e4.png")
NAMES = [
    "ballot", "bell", "briefcase", "chat", "check", "cross",
    "crown", "door", "exit", "fullscreen", "gear", "ghost",
    "hand", "heart", "home", "info", "knife", "mask",
    "moon", "mute", "people", "pistol", "play", "search",
    "shield", "skull", "sun", "trophy", "volume", "unused_lock",
    "unused_key", "unused_envelope", "unused_user", "clock", "unused_pin", "unused_eye",
]


def main() -> None:
    MASTER.parent.mkdir(parents=True, exist_ok=True)
    if not MASTER.exists():
        shutil.copy2(GENERATED, MASTER)
    with Image.open(MASTER) as atlas:
        atlas = atlas.convert("RGBA")
        cell_w = atlas.width / 6
        cell_h = atlas.height / 6
        for i, name in enumerate(NAMES):
            if name.startswith("unused_"):
                continue
            x, y = i % 6, i // 6
            cell = atlas.crop((round(x * cell_w), round(y * cell_h), round((x + 1) * cell_w), round((y + 1) * cell_h)))
            bounds = cell.getbbox()
            if bounds:
                cell = cell.crop(bounds)
            cell.thumbnail((56, 56), Image.Resampling.LANCZOS)
            output = Image.new("RGBA", (64, 64))
            output.alpha_composite(cell, ((64 - cell.width) // 2, (64 - cell.height) // 2))
            output.save(ROOT / f"assets/ui/icon_{name}.png")


if __name__ == "__main__":
    main()
