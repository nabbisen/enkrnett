#!/usr/bin/env python3
"""What an OpenWrt package file states of itself (RFC 018 §1.9; ENK-BUILD-012): its name, its
version, the directory of its recipe in OpenWrt's source ("origin") and its licence.

The file is read with the apk of the pinned Image Builder (staging_dir/host/bin/apk, `adbdump`).
A package that states no licence gets None; nothing is made up for it. The same file lists what the
package installs: a file or a link among the firmware files asks for a notice (RFC 018 §1.9).

    openwrt/apk_record.py APK FILE...             one line of JSON per file
    openwrt/apk_record.py --firmware APK FILE...  one line per file or link under lib/firmware:
                                                  the package file, a tab, the path in it
"""
import json
import re
import subprocess
import sys

FIELDS = ("name", "version", "origin", "license")
FIRMWARE = "lib/firmware"


def unusual(package, field, value):
    """None, or what is said of a printed field of a package that holds a character which is no
    letter or digit of ASCII and none of . _ ~ + / : - (in a licence, the space besides). These
    fields are printed in the documents and the index, so a person reads an unusual one before it
    is locked, and widens the set here if it is harmless (RFC 018 §1.9)."""
    allowed = r"[A-Za-z0-9._~+/:\- ]*" if field == "licence" else r"[A-Za-z0-9._~+/:\-]*"
    if value is None or re.fullmatch(allowed, value):
        return None
    return f"{ascii(package)}: its {field} holds a character outside the usual ones: {ascii(value)}"


def dumped(apk, path):
    return subprocess.run([apk, "adbdump", path], capture_output=True, text=True, check=True).stdout


def firmware(apk, path):
    """The files and links the package installs under /lib/firmware. A directory alone is none."""
    found, directory, listed = [], None, False
    lines = iter(dumped(apk, path).splitlines())
    for line in lines:
        if line.startswith("paths:"):
            listed = True
            break
    for line in lines:
        if line and not line.startswith(" "):
            break
        # A directory is an item of `paths`, at two spaces; a file or link in it an item of its
        # `files`, at six. The root directory is the first item and has no name.
        if line.startswith("  - "):
            key, _, value = line[4:].partition(": ")
            directory = value if key == "name" else ""
        elif line.startswith("      - name: "):
            if directory is None:
                raise ValueError(f"{path}: a file before the first directory")
            if directory == FIRMWARE or directory.startswith(FIRMWARE + "/"):
                found.append(f"{directory}/{line[14:]}")
    if not listed:
        raise ValueError(f"{path}: no list of paths")
    return found


def read(apk, path):
    """{"name", "version", "origin", "license"} of the package file at `path`."""
    dump = dumped(apk, path)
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
    listing = sys.argv[1:2] == ["--firmware"]
    arguments = sys.argv[2:] if listing else sys.argv[1:]
    if len(arguments) < 2:
        sys.exit(f"usage: {sys.argv[0]} [--firmware] APK FILE...")
    if listing:
        for path in arguments[1:]:
            for found in firmware(arguments[0], path):
                print(path, found, sep="\t")
        return
    for path in arguments[1:]:
        print(json.dumps({"file": path, **read(arguments[0], path)}, ensure_ascii=False))


if __name__ == "__main__":
    main()
