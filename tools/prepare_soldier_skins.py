"""Fit locally supplied soldier meshes to AimForge's existing NativeRig."""
import io
import json
import re
import struct
from pathlib import Path

import numpy as np
from PIL import Image

ROOT = Path(__file__).resolve().parents[1]
SOURCE = ROOT / "Sketchfab" / "soldier"
DEST = ROOT / "art" / "characters" / "skins"
FILES = [
    "eft_-_black_division_pm_gmodgarrys_mod",
    "eft_-_shturman_pm_gmodgarrys_mod",
    "re7_umbrella_soldier_sfm",
    "codmw2_-_custom_velikan_gmodgarrys_mod",
    "polish_soldier",
    "s.w.a.t._operator",
    "s.w.a.t._operator-_remastered",
    "s.w.a.t._operator-_4k_followers_special_remaster",
]


def read(path):
    data = path.read_bytes()
    size = struct.unpack_from("<I", data, 12)[0]
    return json.loads(data[20:20 + size]), memoryview(data)[28 + size:]


def values(doc, binary, index):
    a = doc["accessors"][index]
    v = doc["bufferViews"][a["bufferView"]]
    typ = {5121: "u1", 5123: "<u2", 5125: "<u4", 5126: "<f4"}[a["componentType"]]
    width = {"SCALAR": 1, "VEC2": 2, "VEC3": 3, "VEC4": 4, "MAT4": 16}[a["type"]]
    unit = np.dtype(typ).itemsize
    return np.ndarray((a["count"], width), dtype=typ, buffer=binary,
                      offset=v.get("byteOffset", 0) + a.get("byteOffset", 0),
                      strides=(v.get("byteStride", unit * width), unit)).copy()


def polish_names():
    names = {1: "Hips", 2: "Hips", 3: "Chest", 4: "Neck", 5: "Head"}
    for side, leg, arm, digits, thumb in [
        ("Left", 7, [6, 13, 14, 15], 19, 16),
        ("Right", 10, [35, 36, 37, 38], 42, 39),
    ]:
        for step, part in enumerate(("UpperLeg", "LowerLeg", "Foot")):names[leg + step] = side + part
        for index, part in zip(arm, ("Shoulder", "UpperArm", "LowerArm", "Hand")):
            names[index] = side + part
        for j in range(3):names[thumb + j] = f"{side}HandThumb{j + 1}"
        for i, digit in enumerate(("Index", "Middle", "Ring", "Pinky")):
            for j in range(4):names[digits + i + j * 4] = f"{side}Hand{digit}{j + 1}"
    return names


POLISH = polish_names()
VALVE_BODY = dict(Pelvis="Hips", Spine="Spine", Spine1="Spine", Spine2="Chest",
                  Spine4="Chest", Neck1="Neck", Head1="Head")
VALVE_LIMBS = dict(Clavicle="Shoulder", UpperArm="UpperArm", Forearm="LowerArm",
                   Hand="Hand", Thigh="UpperLeg", Calf="LowerLeg", Foot="Foot", Toe0="ToeBase")
VALVE_HELPERS = dict(Ulna="LowerArm", Wrist="Hand", Shoulder="UpperArm", Trapezius="Shoulder",
                     Thigh_Twist1="UpperLeg", Thigh_Twist2="UpperLeg", Knee="LowerLeg")


def canonical(name):
    if name.endswith("_base_soldier1"):
        match = re.search(r"Bone[.]([0-9]+)", name)
        return POLISH.get(int(match[1]), "Root") if match else "Root"
    if "mixamorig:" in name:
        key = re.sub(r"_[0-9]+$", "", name.split(":", 1)[1])
        if key in ("Spine1", "Spine2"):return "Chest"
        for side in ("Left", "Right"):
            for old, new in (("Arm", "UpperArm"), ("ForeArm", "LowerArm"),
                             ("UpLeg", "UpperLeg"), ("Leg", "LowerLeg")):
                if key == side + old:return side + new
        return key
    if "Bip01_" in name:
        key = re.sub(r"_[0-9]+$", "", name.split("Bip01_", 1)[1])
        if key in VALVE_BODY:return VALVE_BODY[key]
        match = re.fullmatch(r"([LR])_(.+)", key)
        if match:
            side = "Left" if match[1] == "L" else "Right"
            part = match[2]
            if part in VALVE_LIMBS:return side + VALVE_LIMBS[part]
            if part in VALVE_HELPERS:return side + VALVE_HELPERS[part]
            digit = re.fullmatch(r"Finger([0-4])([12]?)(_end)?", part)
            if digit:
                tip = 4 if digit[3] else int(digit[2] or 0) + 1
                return f"{side}Hand{('Thumb', 'Index', 'Middle', 'Ring', 'Pinky')[int(digit[1])]}{tip}"
    return "Root" if "rootJoint" in name else None


def shortest_rotation(a, b):
    a = a / max(np.linalg.norm(a), 1e-8)
    b = b / max(np.linalg.norm(b), 1e-8)
    axis = np.cross(a, b)
    cosine = float(a @ b)
    if cosine < -.95 or np.linalg.norm(axis) < 1e-6:return np.eye(3)
    x, y, z = axis
    cross = np.array([[0., -z, y], [z, 0., -x], [-y, x, 0.]])
    return np.eye(3) + cross + cross @ cross / (1. + cosine)


def keep_mesh(name, node_name, material):
    if name == FILES[0] and ("gasmask" in material or material == "USEC_head_3"):return False
    if name == FILES[1] and "backpack" in material and material != "backpack_paratus_3_day":return False
    if name == FILES[2] and node_name in {"Object_231", "Object_230", "Object_233"}:return False
    return True


def build(name, native, native_bin):
    src, binary = read(SOURCE / f"{name}.glb")
    skin = src["skins"][0]
    target_skin = native["skins"][0]
    bones = target_skin["joints"]
    target_names = [native["nodes"][j]["name"] for j in bones]
    src_joints = skin["joints"]
    parents = {c: i for i, n in enumerate(src["nodes"]) for c in n.get("children", [])}
    lookup = {j: i for i, j in enumerate(src_joints)}
    direct = [canonical(src["nodes"][j]["name"]) for j in src_joints]
    src_rest = np.linalg.inv(values(src, binary, skin["inverseBindMatrices"]).reshape(-1, 4, 4).transpose(0, 2, 1))[:, :3, 3]
    target_binds = values(native, native_bin, target_skin["inverseBindMatrices"])
    target_rest = np.linalg.inv(target_binds.reshape(-1, 4, 4).transpose(0, 2, 1))[:, :3, 3]
    source_basis = np.eye(3)
    if name == "polish_soldier":source_basis = np.array([[1, 0, 0], [0, 0, 1], [0, -1, 0]])
    src_rest = src_rest @ source_basis.T
    first = {}
    for i, key in enumerate(direct):
        if key not in target_names:continue
        name_at_joint = src["nodes"][src_joints[i]]["name"]
        if any(f"_{helper}_" in name_at_joint for helper in VALVE_HELPERS):continue
        if key not in first or np.linalg.norm(src_rest[first[key]]) < 1e-5:first[key] = i
    required = ["Hips", "Head", "LeftHand", "RightHand", "LeftFoot", "RightFoot"]
    if not all(key in first for key in required):raise ValueError((name, "incomplete humanoid mapping"))
    for side in ("Left", "Right"):
        shoulder = first.get(side + "Shoulder")
        if shoulder is not None and np.linalg.norm(src_rest[shoulder]) < 1e-5:
            upper = src_rest[first[side + "UpperArm"]]
            midline = np.array([0., upper[1] + .6, upper[2]])
            src_rest[shoulder] = .58 * upper + .42 * midline
        for part, before, after in (("LowerArm", "UpperArm", "Hand"), ("LowerLeg", "UpperLeg", "Foot")):
            keys = [side + item for item in (part, before, after)]
            if not all(key in first for key in keys):continue
            joint, start, end = (first[key] for key in keys)
            # Some Valve exports leave an identity inverse bind on the main
            # segment while assigning the vertices to twist helper joints.
            if np.linalg.norm(src_rest[joint]) < 1e-5:
                src_rest[joint] = .5 * (src_rest[start] + src_rest[end])
    heights = src_rest[first["Head"], 1] - min(src_rest[first[side + "Foot"], 1] for side in ("Left", "Right"))
    scale = (target_rest[target_names.index("Head"), 1] - target_rest[target_names.index("LeftFoot"), 1]) / heights
    if not .005 < scale < 3.:raise ValueError((name, "unexpected units", scale))
    src_rest *= scale
    resolved = []
    rotations = []
    offsets = []
    for i, node in enumerate(src_joints):
        anchor = i
        while direct[anchor] not in target_names and (parent := parents.get(src_joints[anchor])) in lookup:
            anchor = lookup[parent]
        key = direct[anchor] if direct[anchor] in target_names else "Hips"
        source_name = src["nodes"][src_joints[anchor]]["name"]
        if key in first and (np.linalg.norm(src_rest[anchor]) < 1e-5 or
                             any(f"_{helper}_" in source_name for helper in VALVE_HELPERS)):
            anchor = first[key]
        dest_id = target_names.index(key)
        child_key = None
        for side in ("Left", "Right"):
            for segment, child in (("UpperArm", "LowerArm"), ("LowerArm", "Hand"), ("Hand", "HandMiddle2"),
                                   ("UpperLeg", "LowerLeg"), ("LowerLeg", "Foot"), ("Foot", "ToeBase")):
                if key == side + segment:child_key = side + child
            if re.fullmatch(side + r"Hand[A-Za-z]+[1-3]", key):
                child_key = key[:-1] + str(int(key[-1]) + 1)
        rot = np.eye(3)
        if child_key in first and child_key in target_names:
            rot = shortest_rotation(src_rest[first[child_key]] - src_rest[anchor],
                                    target_rest[target_names.index(child_key)] - target_rest[dest_id])
        resolved.append(dest_id)
        rotations.append(rot)
        offsets.append(target_rest[dest_id] - rot @ src_rest[anchor])
    resolved, rotations, offsets = map(np.array, (resolved, rotations, offsets))

    result = {k: src[k] for k in ("materials", "textures", "images", "samplers", "extensionsUsed") if k in src}
    result.update(asset={"version": "2.0", "generator": "AimForge NativeRig skin tool"},
                  accessors=[], bufferViews=[], meshes=[], buffers=[], nodes=[], scene=0)
    out = bytearray()

    def buffer(payload, target=None):
        out.extend(bytes(-len(out) % 4))
        view = dict(buffer=0, byteOffset=len(out), byteLength=len(payload))
        if target:view["target"] = target
        result["bufferViews"].append(view)
        out.extend(payload)
        return len(result["bufferViews"]) - 1

    def accessor(array, kind, component=5126, target=None, bounds=False):
        entry = dict(bufferView=buffer(array.tobytes(), target), count=len(array), type=kind,
                     componentType=component)
        if bounds:entry.update(min=array.min(0).tolist(), max=array.max(0).tolist())
        result["accessors"].append(entry)
        return len(result["accessors"]) - 1

    bind = accessor(target_binds, "MAT4")
    bone_map = {old: new for new, old in enumerate(bones)}
    for old in bones:
        node = {k: v for k, v in native["nodes"][old].items() if k != "children"}
        children = [bone_map[c] for c in native["nodes"][old].get("children", []) if c in bone_map]
        if children:node["children"] = children
        result["nodes"].append(node)
    result["skins"] = [{"joints": list(range(len(bones))), "inverseBindMatrices": bind, "skeleton": 0}]

    primitives = []
    for node in src["nodes"]:
        if node.get("skin") != 0 or "mesh" not in node:continue
        for p in src["meshes"][node["mesh"]]["primitives"]:
            mat_id = p.get("material", 0)
            mat = src["materials"][mat_id]
            if not keep_mesh(name, node["name"], mat.get("name", "")):continue
            attrs = p["attributes"]
            src_pos = values(src, binary, attrs["POSITION"]) @ source_basis.T * scale
            src_norm = values(src, binary, attrs["NORMAL"]) @ source_basis.T
            joints = values(src, binary, attrs["JOINTS_0"])
            weights = values(src, binary, attrs["WEIGHTS_0"]).astype(np.float32)
            weights /= np.maximum(weights.sum(axis=1, keepdims=True), 1e-8)
            pose_pos = np.zeros_like(src_pos)
            pose_norm = np.zeros_like(src_norm)
            for i in range(4):
                j = joints[:, i]
                w = weights[:, i, None]
                pose_pos += (np.einsum("nij,nj->ni", rotations[j], src_pos) + offsets[j]) * w
                pose_norm += np.einsum("nij,nj->ni", rotations[j], src_norm) * w
            pose_norm /= np.maximum(np.linalg.norm(pose_norm, axis=1, keepdims=True), 1e-8)
            attributes = {
                "POSITION": accessor(pose_pos.astype("<f4"), "VEC3", target=34962, bounds=True),
                "NORMAL": accessor(pose_norm.astype("<f4"), "VEC3", target=34962),
                "JOINTS_0": accessor(resolved[joints].astype("<u2"), "VEC4", 5123, 34962),
                "WEIGHTS_0": accessor(weights.astype("<f4"), "VEC4", target=34962),
            }
            for uv in ("TEXCOORD_0", "TEXCOORD_1", "TEXCOORD_2", "TEXCOORD_3"):
                if uv in attrs:attributes[uv] = accessor(values(src, binary, attrs[uv]), "VEC2", target=34962)
            indices = values(src, binary, p["indices"]).astype("<u4")
            primitives.append(dict(attributes=attributes, indices=accessor(indices, "SCALAR", 5125, 34963), material=mat_id))
    result["meshes"] = [{"name": "SWAT_Body", "primitives": primitives}]
    result["nodes"].append({"name": "SWAT_Body", "mesh": 0, "skin": 0})
    result["scenes"] = [{"nodes": [0, len(bones)]}]

    for image in result.get("images", []):
        view = src["bufferViews"][image["bufferView"]]
        start = view.get("byteOffset", 0)
        picture = Image.open(io.BytesIO(binary[start:start + view["byteLength"]]))
        picture.thumbnail((512, 512), Image.Resampling.LANCZOS)
        packed = io.BytesIO()
        if "A" in picture.getbands():
            picture.save(packed, "PNG", optimize=True)
            image["mimeType"] = "image/png"
        else:
            picture.convert("RGB").save(packed, "JPEG", quality=88, optimize=True)
            image["mimeType"] = "image/jpeg"
        image["bufferView"] = buffer(packed.getvalue())
    out.extend(bytes(-len(out) % 4))
    result["buffers"] = [{"byteLength": len(out)}]
    header = json.dumps(result, separators=(",", ":")).encode()
    header += b" " * (-len(header) % 4)
    idx = FILES.index(name)
    path = DEST / f"{idx}.glb"
    path.write_bytes(struct.pack("<4sII", b"glTF", 2, 28 + len(header) + len(out))
                     + struct.pack("<I4s", len(header), b"JSON") + header
                     + struct.pack("<I4s", len(out), b"BIN\x00") + out)
    print(f"{idx}: {name} {path.stat().st_size / 1e6:.1f} MB, {len(primitives)} surfaces", flush=True)


if __name__ == "__main__":
    native, binary = read(ROOT / "art" / "characters" / "native.glb")
    DEST.mkdir(parents=True, exist_ok=True)
    for name in FILES:build(name, native, binary)
