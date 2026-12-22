#!/usr/bin/env python3
"""Patch exported iOS Info.plist to guarantee 120fps ProMotion, PlayStation controller support, and Files access."""

import plistlib
import sys
from pathlib import Path


def patch_plist(plist_path: Path) -> None:
    with plist_path.open("rb") as f:
        data = plistlib.load(f)

    # Unlock 120Hz ProMotion frame rate on iPhone Pro models
    data["CADisableMinimumFrameDurationOnPhone"] = True
    # Enable native PlayStation DualSense / DualShock controller interaction
    data["GCSupportsControllerUserInteraction"] = True
    data["GCRequiresControllerUserInteraction"] = False
    # Allow user to inspect/backup user://packs and saves in the iOS Files app
    data["UIFileSharingEnabled"] = True
    data["LSSupportsOpeningDocumentsInPlace"] = True

    with plist_path.open("wb") as f:
        plistlib.dump(data, f)


def main() -> int:
    if len(sys.argv) < 2:
        print("Usage: patch_ios_plist.py <path/to/Info.plist>", file=sys.stderr)
        return 1
    p = Path(sys.argv[1])
    if not p.is_file():
        print(f"Info.plist not found: {p}", file=sys.stderr)
        return 1
    patch_plist(p)
    print(f"Patched {p} successfully.")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
