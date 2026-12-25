"""Convert a local, cropped ESRI ASCII elevation grid in metres to AimForge map v2."""
import argparse
import json
import math
from pathlib import Path


def convert(path):
    with path.open(encoding="utf-8-sig") as src:
        header = {}
        for _ in range(6):
            key, value = src.readline().split()
            header[key.lower()] = float(value)
        cols, rows = int(header["ncols"]), int(header["nrows"])
        cell = header["cellsize"]
        width, depth = (cols-1)*cell, (rows-1)*cell
        if not (0.5 <= cell <= 8 and min(width, depth) >= 18 and cols*rows <= 40000
                and width*depth <= 15000):
            raise ValueError("Crop to 18+ m per axis, <=15000 m² and <=40000 samples, 0.5–8 m spacing")
        values = []
        for _ in range(rows):
            row = list(map(float, src.readline().split()))
            if len(row) != cols or any(not math.isfinite(v) or v == header["nodata_value"] for v in row):
                raise ValueError("Missing elevation or NODATA, fill voids in the GIS first")
            values.append(row)
        if src.read().strip():
            raise ValueError("Too many rows")
    datum = min(map(min, values))
    heights = [[round(v-datum, 3) for v in row] for row in values]
    if max(map(max, heights)) > 10000:
        raise ValueError("Elevation range exceeds map limits")
    x, z = width/2, depth/2
    return dict(version=2, name="Địa hình khảo sát", theme=3, bounds=[-x,-z,x,z],
                player=[0,z-4,0], speaker=[x-2,z-2], ground="#526847", weather="clear",
                gates=[[round(x*i*.35,3),-z,0] for i in range(-2,3)],
                cover=[], obstacles=[], terrain=dict(cell=cell, samples=heights, ops=[]),
                meta=dict(datum_m=datum, source_grid=header))


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("dem", type=Path)
    parser.add_argument("output", type=Path)
    args = parser.parse_args()
    content = json.dumps(convert(args.dem), ensure_ascii=False, allow_nan=False, separators=(",", ":"))
    if len(content.encode()) > 2097152:
        parser.error("JSON exceeds 2 MiB")
    with args.output.open("x", encoding="utf-8") as f:
        f.write(content)
