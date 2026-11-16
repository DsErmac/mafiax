"""Copy the game into a build-only source tree without editor/test tooling."""

from __future__ import annotations

import os
import shutil
import sys
import tempfile
from pathlib import Path


PROJECT = Path(__file__).resolve().parents[1]
BUILDS = (PROJECT / "builds").resolve()
SKIP_ROOT_DIRS = {".git", ".godot", "art", "builds", "docs", "tests", "tmp", "tools"}
SKIP_ADDONS = {"godot_ai", "godot-git-plugin"}


def main() -> None:
    if len(sys.argv) not in (2, 3) or (len(sys.argv) == 3 and sys.argv[1] != "--temp"):
        raise SystemExit("Usage: python tools/make_release_source.py [--temp] <new-directory-name>")
    parent = Path(tempfile.gettempdir()).resolve() if len(sys.argv) == 3 else BUILDS
    destination = (parent / sys.argv[-1]).resolve()
    if destination.parent != parent or destination.exists():
        raise SystemExit("Destination must be a new direct child of the selected folder")

    copied = 0
    for folder, directories, files in os.walk(PROJECT):
        source_dir = Path(folder)
        relative = source_dir.relative_to(PROJECT)
        if relative == Path("."):
            directories[:] = [name for name in directories if name not in SKIP_ROOT_DIRS]
        elif relative == Path("addons"):
            directories[:] = [name for name in directories if name not in SKIP_ADDONS]
        for name in files:
            if name.endswith(".md") or (name.startswith("~") and name.endswith(".TMP")):
                continue
            source = source_dir / name
            target = destination / relative / name
            target.parent.mkdir(parents=True, exist_ok=True)
            shutil.copy2(source, target)
            copied += 1

    project_file = destination / "project.godot"
    project_text = project_file.read_text(encoding="utf-8")
    helper = '_mcp_game_helper="*res://addons/godot_ai/runtime/game_helper.gd"\n'
    plugins = 'enabled=PackedStringArray("res://addons/epic-online-services-godot/plugin.cfg", "res://addons/godot_ai/plugin.cfg")'
    vcs = '[editor]\n\nversion_control/plugin_name="GitPlugin"\nversion_control/autoload_on_startup=true\n\n'
    if project_text.count(helper) != 1 or project_text.count(plugins) != 1 or project_text.count(vcs) != 1:
        raise SystemExit("Unexpected Godot project configuration; release source needs review")
    project_text = project_text.replace(helper, "").replace(vcs, "").replace(
        plugins, 'enabled=PackedStringArray("res://addons/epic-online-services-godot/plugin.cfg")'
    )
    project_file.write_text(project_text, encoding="utf-8")
    print(f"Release source: {destination} ({copied} files; editor helper omitted)")


if __name__ == "__main__":
    main()
