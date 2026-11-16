"""Verify a MafiaX Windows ZIP against its export directory."""

from __future__ import annotations

import hashlib
import sys
import zipfile
from pathlib import Path


EXPECTED = {
    "MafiaX.exe",
    "EOSSDK-Win64-Shipping.dll",
    "libeosg.windows.template_release.x86_64.dll",
    "xaudio2_9redist.dll",
}


def main() -> None:
    if len(sys.argv) != 3:
        raise SystemExit("Usage: python tools/verify_windows_package.py <zip> <export-directory>")
    archive = Path(sys.argv[1])
    export_dir = Path(sys.argv[2])
    with zipfile.ZipFile(archive) as packed:
        names = set(packed.namelist())
        if names != EXPECTED:
            raise SystemExit(f"Unexpected archive entries: {names ^ EXPECTED}")
        bad = packed.testzip()
        if bad:
            raise SystemExit(f"CRC failed: {bad}")
        for name in sorted(names):
            source = export_dir / name
            if not source.is_file():
                raise SystemExit(f"Missing exported file: {source}")
            packed_hash = hashlib.sha256(packed.read(name)).digest()
            exported_hash = hashlib.sha256(source.read_bytes()).digest()
            if packed_hash != exported_hash:
                raise SystemExit(f"SHA-256 mismatch: {name}")
            print(f"OK {name}")
    print(f"ZIP SHA-256: {hashlib.sha256(archive.read_bytes()).hexdigest()}")


if __name__ == "__main__":
    main()
