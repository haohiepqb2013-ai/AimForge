"""Resize embedded textures without changing source geometry, binds, or nodes."""
import io
import json
import re
import struct

from PIL import Image

from prepare_soldier_skins import FILES, ROOT, SOURCE, canonical, read

DEST = ROOT / "art" / "characters" / "original_skins"


def build(skin_id, name):
    source = SOURCE / f"{name}.glb"
    doc, binary = read(source)
    views = doc["bufferViews"]
    images = {image["bufferView"]: image for image in doc.get("images", [])}
    color_images = {
        doc["textures"][p["baseColorTexture"]["index"]]["source"]
        for material in doc.get("materials", [])
        if "baseColorTexture" in (p := material.get("pbrMetallicRoughness", {}))
    }
    color_views = {doc["images"][index]["bufferView"] for index in color_images}
    output = bytearray()
    for index, view in enumerate(views):
        start = view.get("byteOffset", 0)
        payload = binary[start:start + view["byteLength"]]
        if index in images:
            picture = Image.open(io.BytesIO(payload))
            limit = 1024 if index in color_views else 512
            if max(picture.size) > limit or index in color_views:
                picture.thumbnail((limit, limit), Image.Resampling.LANCZOS)
                packed = io.BytesIO()
                opaque = "A" not in picture.getbands() and "transparency" not in picture.info
                if opaque and index in color_views:
                    picture.convert("RGB").save(packed, "JPEG", quality=90, optimize=True)
                    images[index]["mimeType"] = "image/jpeg"
                else:
                    picture.convert("RGBA" if not opaque else "RGB").save(packed, "PNG", optimize=True)
                    images[index]["mimeType"] = "image/png"
                payload = packed.getvalue()
        output.extend(bytes(-len(output) % 4))
        view.update(buffer=0, byteOffset=len(output), byteLength=len(payload))
        output.extend(payload)
    output.extend(bytes(-len(output) % 4))
    doc["buffers"] = [{"byteLength": len(output)}]
    data = json.dumps(doc, separators=(",", ":")).encode()
    data += b" " * (-len(data) % 4)
    (DEST / f"{skin_id}.glb").write_bytes(
        struct.pack("<4sII", b"glTF", 2, 28 + len(data) + len(output))
        + struct.pack("<I4s", len(data), b"JSON") + data
        + struct.pack("<I4s", len(output), b"BIN\x00") + output
    )
    aliases = {}
    for joint in doc["skins"][0]["joints"]:
        original = doc["nodes"][joint]["name"]
        bone = canonical(original)
        if bone:
            aliases[original] = bone
            aliases[re.sub(r"[:/]", "_", original)] = bone
    return aliases


if __name__ == "__main__":
    DEST.mkdir(parents=True, exist_ok=True)
    maps = [build(i, name) for i, name in enumerate(FILES)]
    (DEST / "bones.json").write_text(json.dumps(maps, ensure_ascii=False, indent=2) + "\n", encoding="utf8")
