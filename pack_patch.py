"""python pack_patch.py pack1 2 base.zip latest.zip patch1.zip
Pass ALL previous patches in order. Run in an empty output directory.
"""
from pathlib import Path
import sys, re, zipfile

def build(pack, number, base, latest, *prior):
    assert_tag = lambda n: f"{pack}-patch{n}" if n else pack
    if not re.fullmatch(r"pack[1-9][0-9]*", pack) or number != len(prior)+1:
        raise ValueError("Supply base and every previous patch of this pack")
    changed = set()
    version = "AimForge/VERSION.txt"
    def index(path, n):
        with zipfile.ZipFile(path) as z:
            if z.read(version).decode().strip() != assert_tag(n) or z.testzip():
                raise ValueError(path)
            return set(z.namelist())
    old = index(base, 0)
    new = index(latest, number)
    for n, path in enumerate(prior, 1):
        changed.update(index(path, n))
    if (old | changed) - new:
        raise ValueError("Deleted files require a new full pack")
    with zipfile.ZipFile(base) as a, zipfile.ZipFile(latest) as b:
        changed.update(k for k in new if k not in old or a.read(k) != b.read(k))
        out = Path(f"AimForge-{assert_tag(number)}-Win64.zip")
        with zipfile.ZipFile(out, "x", zipfile.ZIP_DEFLATED) as z:
            for k in sorted(changed):
                z.writestr(k, b.read(k))
        index(out, number)
        return out

if __name__ == "__main__":
    build(sys.argv[1], int(sys.argv[2]), *sys.argv[3:])
