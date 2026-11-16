"""Install a full-resolution Windows icon from the active MafiaX PNG."""

from pathlib import Path

from PIL import Image


ROOT = Path(__file__).resolve().parents[1]
SOURCE = ROOT / "assets/ui/app_icon.png"
TARGET = ROOT / "assets/ui/app_icon.ico"
SIZES = [(size, size) for size in (16, 32, 48, 64, 128, 256)]


def main() -> None:
    with Image.open(SOURCE) as source:
        icon = source.convert("RGBA")
        if icon.size != (256, 256):
            raise ValueError(f"Expected a 256x256 source image, got {icon.size}")
        icon.save(TARGET, format="ICO", sizes=SIZES)
    print(f"Installed {TARGET} with {len(SIZES)} sizes")


if __name__ == "__main__":
    main()
