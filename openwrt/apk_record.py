#!/usr/bin/env python3
"""What an OpenWrt package file states of itself (RFC 018 §1.9; ENK-BUILD-012): its name, its
version, the directory of its recipe in OpenWrt's source ("origin") and its licence.

The file is read with the apk of the pinned Image Builder (staging_dir/host/bin/apk, `adbdump`).
A package that states no licence gets None; nothing is made up for it.

    openwrt/apk_record.py APK FILE...     one line of JSON per file
"""
import json
import subprocess
import sys

FIELDS = ("name", "version", "origin", "license")


def read(apk, path):
    """{"name", "version", "origin", "license"} of the package file at `path`."""
    dump = subprocess.run([apk, "adbdump", path], capture_output=True, text=True, check=True).stdout
    record = dict.fromkeys(FIELDS)
    lines = iter(dump.splitlines())
    for line in lines:
        if line == "info:":
            break
    else:
        raise ValueError(f"{path}: no info block")
    for line in lines:
        if not line.startswith(" "):
            break
        # A field of the info block stands at exactly two spaces; what is deeper belongs to one.
        if not line.startswith("  ") or line.startswith("   "):
            continue
        key, colon, value = line[2:].partition(": ")
        if key in FIELDS and colon:
            if value.startswith(("|", ">")):
                raise ValueError(f"{path}: {key} runs over several lines, which this does not read")
            record[key] = value
    missing = [f for f in ("name", "version", "origin") if not record[f]]
    if missing:
        raise ValueError(f"{path}: states no {', '.join(missing)}")
    return record


def main():
    if len(sys.argv) < 3:
        sys.exit(f"usage: {sys.argv[0]} APK FILE...")
    for path in sys.argv[2:]:
        print(json.dumps({"file": path, **read(sys.argv[1], path)}, ensure_ascii=False))


if __name__ == "__main__":
    main()
