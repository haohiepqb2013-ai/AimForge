"""Build a local Windows candidate from an allowlist. Never include player data."""
from pathlib import Path
from zipfile import ZipFile, ZIP_DEFLATED
import sys

ROOT = Path(__file__).resolve().parent
files = [ROOT / name for name in ("AimForge.exe", "engine/Godot.exe", "GODOT-LICENSES.txt",
    "PLAY.md", "VERSION.txt", "main.tscn", "project.godot", "missions.json", "art/routes.json", "FOREST.md",
    "MAP_PROMPT.md", "dem_to_map.py")]
for pattern in ("*.gd", "art/*.afm", "art/lab11/shin.afm", "art/lab11/shoe.afm",
                "art/shade*.bin", "examples/*.json", "examples/*.afnav",
                "sound/*.wav", "sound/interface/*.wav", "sound/combat_voice/*.wav", "sound/afterlight.ogg"):
    files.extend(sorted(ROOT.glob(pattern)))
output = Path(sys.argv[1])
with ZipFile(output, "x", compression=ZIP_DEFLATED, compresslevel=3) as archive:
    for path in files:
        if path.is_symlink() or not path.resolve().is_relative_to(ROOT):
            raise ValueError(path)
        archive.write(path, "AimForge/" + path.relative_to(ROOT).as_posix())
with ZipFile(output) as archive:
    if archive.testzip():
        raise ValueError("Damaged ZIP")
    print(len(archive.namelist()), output.stat().st_size)
