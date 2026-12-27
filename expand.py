# SPDX-License-Identifier: AGPL-3.0-only
"""Expand the readable source patches into a fresh private build directory."""
from pathlib import Path
import argparse
import re
import shutil

ROOT = Path(__file__).resolve().parent
GROUPS = ("Adventure", "Brawl", "Modifiers", "Desktop", "BuildTools", "Notices")
SAFE = re.compile(r"^(?:src/(?:new|workshop)/|tools/|licenses/)[A-Za-z0-9._/-]+$")

def main(dest):
    # Each group is a plain unified diff containing only additions to new files.
    # There are no binary patches and no shell commands inside the patch reader.
    if dest.exists() or dest.is_symlink():
        raise ValueError("Choose a new directory for the source tree")
    dest.mkdir(parents=True)
    seen = set()
    for group in GROUPS:
        lines = iter((ROOT / f"{group}.patch").read_text(encoding="utf-8").split("\n"))
        for line in lines:
            if line == "":
                continue
            if not line.startswith("diff --git a/"):
                raise ValueError(f"Bad file header in {group}")
            name = line[13:].split(" b/",1)[0]
            parts = name.split("/")
            if (not SAFE.fullmatch(name) or name.lower() in seen
               or any(p in ("", ".", "..") or p.endswith(".") for p in parts)
               or line != f"diff --git a/{name} b/{name}"):
                raise ValueError(f"Invalid file path in {group}: {name!r}")
            seen.add(name.lower())
            if [next(lines), next(lines), next(lines)] != [
                    "new file mode 100644", "--- /dev/null", "+++ b/" + name]:
                raise ValueError("Unexpected patch operation for " + name)
            block = re.fullmatch(r"@@ -0,0 \+1,(\d+) @@", next(lines))
            if not block or not 1 <= int(block[1]) <= 100000:
                raise ValueError("Bad source block for " + name)
            data = []
            for _ in range(int(block[1])):
                added = next(lines)
                if not added.startswith("+"):
                    raise ValueError("Expected an addition in " + name)
                data.append(added[1:])
            ending = next(lines)
            if ending not in ("", r"\ No newline at end of file"):
                raise ValueError("Missing patch boundary in " + name)
            file = dest / name
            if not file.resolve().is_relative_to(dest.resolve()):
                raise ValueError("Patch path outside source tree")
            file.parent.mkdir(parents=True,exist_ok=True)
            with file.open("xb") as stream:
                stream.write(("\n".join(data) + ("" if ending else "\n")).encode("utf-8"))
    (dest/"src/patches").mkdir(exist_ok=True)
    for name in ("Engine.patch", "Plugin.patch", "Pools.patch"):
        shutil.copyfile(ROOT/name, dest/"src/patches"/name)
    for name in ("CREDITS.md","LICENSE"):
        shutil.copyfile(ROOT/name,dest/name)
    shutil.copyfile(ROOT/"Deploy.ps1",dest/"tools/Deploy.ps1")
    print(f"PASS expanded {len(seen)} source and notice files from plain text")

if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("directory", type=Path)
    main(parser.parse_args().directory)
