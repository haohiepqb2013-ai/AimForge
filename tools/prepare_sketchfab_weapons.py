"""Build lightweight gameplay GLBs from the three local Sketchfab downloads."""
import io
import json
import math
import struct
from pathlib import Path

from PIL import Image

ROOT = Path(__file__).resolve().parents[1]
SOURCE = ROOT / "Sketchfab"
DEST = ROOT / "art" / "weapons" / "sketchfab"
# Uniform scale, orientation, and receiver position in the game's weapon frame.
MODELS = {
    "9mm_pistol": (0, .09, -math.pi / 2, 0., (0., -.018, 0.), (-1.179, .424, 0.)),
    "colt_m4a1_carbine": (2, .12, math.pi, -.155, (0., -.116, 0.), (0., .633, 3.96)),
    "mossberg_590_mariner": (5, .103, 0., 0., (0., -.045, -.10), (0., .60, -4.898)),
}


def build(name, config):
    weapon_id, scale, yaw, pitch, offset, muzzle = config
    data = (SOURCE / f"{name}.glb").read_bytes()
    json_size = struct.unpack_from("<I", data, 12)[0]
    doc = json.loads(data[20:20 + json_size])
    binary = memoryview(data)[28 + json_size:]
    cy, sy, cp, sp = math.cos(yaw), math.sin(yaw), math.cos(pitch), math.sin(pitch)
    columns = [(cy, 0., -sy), (sy * sp, cp, cy * sp), (sy * cp, -sp, cy * cp)]
    matrix = [value * scale for column in columns for value in (*column, 0.)]
    matrix += [*offset, 1.]

    def transform(point):
        return [offset[row] + scale * sum(columns[col][row] * point[col] for col in range(3))
                for row in range(3)]

    def marker(label, position=(0., 0., 0.)):
        doc["nodes"].append({"name": label, "translation": position})
        return len(doc["nodes"]) - 1

    # Loose ammunition and the spare magazine belong to the showcase scene.
    if weapon_id == 2:
        root = next(node for node in doc["nodes"] if node.get("name") == "RootNode")
        root["children"] = [i for i in root["children"] if doc["nodes"][i]["name"] == "m4a1.001"]
        for node in doc["nodes"]:
            if node.get("name", "").startswith(("ammo", "mag_20rnd")):
                node.pop("mesh", None)

    active = sorted({node["mesh"] for node in doc["nodes"] if "mesh" in node})
    mesh_map = {old: new for new, old in enumerate(active)}
    doc["meshes"] = [doc["meshes"][i] for i in active]
    for node in doc["nodes"]:
        if "mesh" in node:node["mesh"] = mesh_map[node["mesh"]]

    primitives = [p for mesh in doc["meshes"] for p in mesh["primitives"]]
    for primitive in primitives:
        primitive["attributes"] = {key: value for key, value in primitive["attributes"].items()
                                  if key in {"POSITION", "NORMAL", "TANGENT", "TEXCOORD_0"}}
    accessor_ids = sorted({p["indices"] for p in primitives}
                          | {i for p in primitives for i in p["attributes"].values()})
    accessor_map = {old: new for new, old in enumerate(accessor_ids)}
    doc["accessors"] = [doc["accessors"][i] for i in accessor_ids]
    for primitive in primitives:
        primitive["indices"] = accessor_map[primitive["indices"]]
        primitive["attributes"] = {k: accessor_map[v] for k, v in primitive["attributes"].items()}

    base_colors = {doc["textures"][m["pbrMetallicRoughness"]["baseColorTexture"]["index"]]["source"]
                   for m in doc["materials"]}
    old_views = doc["bufferViews"]
    output = bytearray()
    views = []

    def source(view):
        start = view.get("byteOffset", 0)
        return binary[start:start + view["byteLength"]]

    def append(payload, view):
        output.extend(b"\0" * (-len(output) % 4))
        views.append(dict(view, buffer=0, byteOffset=len(output), byteLength=len(payload)))
        output.extend(payload)
        return len(views) - 1

    copied = {}
    for accessor in doc["accessors"]:
        old = accessor["bufferView"]
        if old not in copied:copied[old] = append(source(old_views[old]), old_views[old])
        accessor["bufferView"] = copied[old]
    max_dimensions = (1024, 512)
    for i, image in enumerate(doc["images"]):
        texture = Image.open(io.BytesIO(source(old_views[image["bufferView"]]))).convert("RGB")
        limit = max_dimensions[0 if i in base_colors else 1]
        texture.thumbnail((limit, limit), Image.Resampling.LANCZOS)
        packed = io.BytesIO()
        texture.save(packed, "JPEG" if i in base_colors else "PNG", quality=90, optimize=True)
        image["mimeType"] = "image/jpeg" if i in base_colors else "image/png"
        image["bufferView"] = append(packed.getvalue(), {})

    scene = doc["scenes"][doc.get("scene", 0)]
    visual_roots = scene["nodes"]
    doc["nodes"].append({"name": "Artwork", "matrix": matrix, "children": visual_roots})
    artwork = len(doc["nodes"]) - 1
    children = [artwork, marker("Muzzle", transform(muzzle)),
                marker("EjectPort", (.045, .035, -.06)),
                marker("LeftHandIK", (-.055, -.065, -.26)),
                marker("Magazine"), marker("Bolt")]
    scene["nodes"] = children
    output.extend(b"\0" * (-len(output) % 4))
    doc["bufferViews"] = views
    doc["buffers"] = [{"byteLength": len(output)}]
    header = json.dumps(doc, separators=(",", ":")).encode()
    header += b" " * (-len(header) % 4)
    payload = (struct.pack("<4sII", b"glTF", 2, 28 + len(header) + len(output))
               + struct.pack("<I4s", len(header), b"JSON") + header
               + struct.pack("<I4s", len(output), b"BIN\0") + output)
    output_path = DEST / f"{weapon_id}.glb"
    output_path.write_bytes(payload)
    print(f"{name}: {len(data):,} -> {len(payload):,} bytes")


if __name__ == "__main__":
    DEST.mkdir(parents=True, exist_ok=True)
    for model, settings in MODELS.items():
        build(model, settings)
