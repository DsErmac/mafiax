"""Fit the generated four-pose character sheets to Godot's 4x64 sprite format."""
from pathlib import Path
import shutil
from PIL import Image

ROOT = Path(__file__).resolve().parents[1]
SOURCE = ROOT / "art/noir_sources"
GENERATED = Path("/home/sardorbekkmv/.codex/generated_images/01a1885a-dfba-7512-aa5f-2023c082bdfd")
SHEETS = [
    ("player_noir_sheet.png", None),
    ("character_detective.png", "exec-d487b5c7-173a-44c0-b80f-a8d0af60800f.png"),
    ("character_singer.png", "exec-b0107d70-4ae1-4ac0-92d0-530af91a562e.png"),
    ("character_bartender.png", "exec-45f52025-2155-47a0-8f7b-8d1f6b6bde54.png"),
    ("character_doctor.png", "exec-94f04073-9ad7-4e98-85a8-e58725bced86.png"),
    ("character_driver.png", "exec-599bf4ed-2fe8-404f-af64-cd74d25221ad.png"),
    ("character_socialite.png", "exec-a4f29e3d-6839-4f1e-8d65-4a7cd077beff.png"),
    ("character_reporter.png", "exec-9423463f-4e4b-4b6a-8fa0-56edeea40d3b.png"),
    ("character_boss.png", "exec-e9a912a6-dd50-4c9f-abd3-8a0b0324fa52.png"),
    ("character_gambler.png", "exec-d1ca9e05-6037-4553-a9c0-8578a0cfcec8.png"),
]


def main() -> None:
    SOURCE.mkdir(parents=True, exist_ok=True)
    for index, (name, generated_name) in enumerate(SHEETS):
        master = SOURCE / name
        if not master.exists() and generated_name:
            shutil.copy2(GENERATED / generated_name, master)
        with Image.open(master) as image:
            image = image.convert("RGBA")
            result = Image.new("RGBA", (256, 64))
            for frame in range(4):
                x0 = round(frame * image.width / 4)
                x1 = round((frame + 1) * image.width / 4)
                pose = image.crop((x0, 0, x1, image.height))
                bounds = pose.getbbox()
                if bounds:
                    pose = pose.crop(bounds)
                pose.thumbnail((60, 62), Image.Resampling.LANCZOS)
                result.alpha_composite(pose, (frame * 64 + (64 - pose.width) // 2, 64 - pose.height))
            result.save(ROOT / f"assets/sprites/char_{index}.png")


if __name__ == "__main__":
    main()
