"""Record each original rig's motion joints, accessories and shoe contact points."""
import json
import re
from collections import Counter

import numpy as np

from audit_black_division import main as audit_black_division
from prepare_soldier_skins import FILES, ROOT, SOURCE, VALVE_HELPERS, canonical, read, values

OUTPUT = ROOT / "art" / "rig_profiles"
PROFILES = [
    ("black_division", "Black Division"),
    ("shturman", "Shturman"),
    ("umbrella", "Umbrella"),
    ("velikan", "Velikan"),
    ("polish_soldier", "Polish Soldier"),
    ("swat_operator", "SWAT Operator"),
    ("swat_remastered", "SWAT Remastered"),
    ("swat_4k_remaster", "SWAT 4K Remaster"),
]
# Explicit mesh names from each GLB. A marker records a reference on the
# parent joint, while the actual accessory keeps its original skin weights.
GEAR = {
    1: [("Object_79", "Dây đeo", "Chest"), ("Object_81", "Ba lô", "Chest")],
    2: [("Object_224", "Mũ", "Head"), ("Object_229", "Mặt nạ", "Head"),
        ("Object_227", "Bộ lọc", "Head"), ("Object_213", "Đồ lưng", "Chest"),
        ("Object_220", "Túi áo", "Chest")],
    3: [("Object_201", "Mũ", "Head"), ("Object_203", "Kính", "Head"),
        ("Object_155", "Áo giáp", "Chest"), ("Object_167", "Túi áo", "Chest"),
        ("Object_157", "Đai", "Hips")],
    4: [("pol helmet_0", "Mũ", "Head"), ("pol gas mask_0", "Mặt nạ", "Head"),
        ("pol filter_0", "Bộ lọc", "Head"), ("pol bproof_0", "Áo giáp", "Chest"),
        ("magb 2_0", "Túi đạn", "Hips")],
    5: [("Object_11", "Mũ", "Head"), ("Object_27", "Kính", "Head"),
        ("Object_25", "Mặt nạ", "Head"), ("Object_29", "Túi áo", "Chest")],
    6: [("Object_85", "Bộ đồ đầu", "Head")],
    7: [("Object_8", "Bộ đồ đầu", "Head")],
}
BOOTS = {1: ("Object_77",), 2: ("Object_235",), 3: ("Object_195",),
         4: ("boot war1_0",), 5: ("Object_7", "Object_9"), 6: ("Object_84",), 7: ("Object_7",)}
ALTERNATIVES = {
    1: {"Object_83", "Object_85", "Object_87"},
    2: {"Object_230", "Object_231", "Object_233"},
    4: {"WZ96 Beryl_0"},
    5: {f"Object_{i}" for i in range(142, 147)},
}


def motion_name(skin_id, name):
    if "_end_" in name:
        return None
    if "Bip01_" in name:
        part = re.sub(r"_\d+$", "", name.split("Bip01_", 1)[1])
        if part in {"Spine1", "Spine2"} or part[2:] in VALVE_HELPERS:
            return None
    if skin_id == 4:
        if name == "Bone_base_soldier1":
            return None
        if name == "Bone.002_base_soldier1":
            return "Spine"
    if skin_id == 5 and name == "mixamorig:Spine1_52":
        return None
    return canonical(name)


def local_matrix(node):
    if "matrix" in node:
        return np.array(node["matrix"]).reshape(4, 4).T
    x, y, z, w = node.get("rotation", (0, 0, 0, 1))
    rotation = np.array([
        [1 - 2*(y*y+z*z), 2*(x*y-z*w), 2*(x*z+y*w)],
        [2*(x*y+z*w), 1 - 2*(x*x+z*z), 2*(y*z-x*w)],
        [2*(x*z-y*w), 2*(y*z+x*w), 1 - 2*(x*x+y*y)],
    ])
    result = np.eye(4)
    result[:3, :3] = rotation * np.array(node.get("scale", (1, 1, 1)))
    result[:3, 3] = node.get("translation", (0, 0, 0))
    return result


def audit(skin_id):
    doc, binary = read(SOURCE / f"{FILES[skin_id]}.glb")
    nodes = doc["nodes"]
    skin = doc["skins"][0]
    joints = skin["joints"]
    names = [nodes[node]["name"] for node in joints]
    parents = {child: parent for parent, node in enumerate(nodes) for child in node.get("children", [])}
    inverse_binds = values(doc, binary, skin["inverseBindMatrices"]).reshape(-1, 4, 4).transpose(0, 2, 1)
    rest = np.linalg.inv(inverse_binds)
    mapping = {name: label for name in names if (label := motion_name(skin_id, name))}
    duplicates = [label for label, count in Counter(mapping.values()).items() if count > 1]
    if duplicates:
        raise ValueError((skin_id, duplicates))
    reverse = {label: names.index(name) for name, label in mapping.items()}
    for side in ("Left", "Right"):
        for chain in (("UpperArm", "LowerArm", "Hand"), ("UpperLeg", "LowerLeg", "Foot")):
            a, b, c = [joints[reverse[side+p]] for p in chain]
            if parents[b] != a or parents[c] != b:
                raise ValueError((skin_id, side, chain))

    meshes, rigid, inventory = {}, {}, []
    hidden = set(ALTERNATIVES.get(skin_id, ()))
    for index, node in enumerate(nodes):
        if "mesh" not in node:
            continue
        name = node["name"]
        sections = []
        for primitive in doc["meshes"][node["mesh"]]["primitives"]:
            material = doc["materials"][primitive["material"]].get("name", "")
            attr = primitive["attributes"]
            vertices = values(doc, binary, attr["POSITION"])
            sections.append(vertices)
            item = {"mesh": name, "material": material}
            if node.get("skin") == 0:
                ji = values(doc, binary, attr["JOINTS_0"])
                weights = values(doc, binary, attr["WEIGHTS_0"])
                totals = np.bincount(ji.ravel(), weights=weights.ravel(), minlength=len(names))
                item["influences"] = {names[j]: round(float(totals[j]/totals.sum()), 3)
                                      for j in np.argsort(totals)[::-1] if totals[j] > .01*totals.sum()}
            else:
                ancestor = parents.get(index)
                while ancestor is not None and ancestor not in joints:
                    ancestor = parents.get(ancestor)
                item["parent_joint"] = nodes[ancestor]["name"] if ancestor is not None else ""
                if skin_id in (6, 7) and material=="KSVR":
                    hidden.add(name)
            inventory.append(item)
        if node.get("skin") == 0:
            meshes[name] = np.concatenate(sections)
        else:
            rigid[name] = (index, np.concatenate(sections))

    def marker(label, group, joint, point, joint_local=False):
        i = reverse[joint]
        local = point if joint_local else (inverse_binds[i] @ np.append(point, 1.))[:3]
        return {"name": label, "group": group, "bone": names[i], "offset": local.round(5).tolist()}

    markers = []
    for mesh, label, joint in GEAR[skin_id]:
        if mesh in meshes:
            v = meshes[mesh]
            markers.append(marker(label, "gear", joint, (v.min(0)+v.max(0))*.5))
        else:
            index, v = rigid[mesh]
            transform = np.eye(4)
            while index != joints[reverse[joint]]:
                transform = local_matrix(nodes[index]) @ transform
                index = parents[index]
            center = (transform @ np.append((v.min(0)+v.max(0))*.5, 1.))[:3]
            markers.append(marker(label, "gear", joint, center, joint_local=True))

    # Polish Soldier stores the binds vertically on Z; the other seven are Y-up.
    up = 2 if skin_id==4 else 1
    forward = 1 if skin_id==4 else 2
    direction = -1 if skin_id==4 else 1
    sole = np.concatenate([meshes[k] for k in BOOTS[skin_id]])
    ankles = [rest[reverse[side+"Foot"], :3, 3] for side in ["Left", "Right"]]
    midline = (ankles[0][0]+ankles[1][0])*.5
    for i, side in enumerate(["Left", "Right"]):
        sign = 1 if i==0 else -1
        suffix = "T" if i==0 else "P"
        wrist, knuckle = [rest[reverse[side+key], :3, 3] for key in ("Hand", "HandMiddle1")]
        markers.append(marker(f"Lòng bàn tay {suffix}", "hand", side+"Hand", wrist*.4+knuckle*.6))
        boot = sole[(sole[:, 0]-midline)*sign > 0]
        tolerance = np.linalg.norm(rest[reverse["Head"], :3, 3]-ankles[i])*.012
        near_floor = boot[boot[:, up] < np.min(boot[:, up])+tolerance]
        projections = near_floor[:, forward]*direction
        for label, joint, edge in [("Gót", "Foot", projections.min()), ("Mũi", "ToeBase", projections.max())]:
            samples = near_floor[np.abs(projections-edge)<tolerance*1.8]
            contact = np.median(samples, axis=0)
            contact[up] = np.min(samples[:, up])
            mapped = side+joint if side+joint in reverse else side+"Foot"
            markers.append(marker(f"{label} {suffix}", "sole", mapped, contact))
    profile = {
        "source": FILES[skin_id]+".glb", "display_name": PROFILES[skin_id][1],
        "joints": [{"name": name, "parent": nodes[parents[node]]["name"] if node in parents else "",
                    "motion": mapping.get(name, ""), "role": "motion" if name in mapping else
                    ("terminal" if "_end_" in name else "follows parent")}
                   for name, node in zip(names, joints)],
        "aliases": mapping, "markers": markers, "equipment": inventory, "hidden_alternatives": sorted(hidden),
    }
    path = OUTPUT / f"{PROFILES[skin_id][0]}.json"
    path.write_text(json.dumps(profile, ensure_ascii=False, indent=2)+"\n", encoding="utf8")
    print(f"{skin_id}: {len(joints)} joints, {len(mapping)} motion mappings, {len(markers)} markers")


if __name__ == "__main__":
    audit_black_division()
    for index in range(1, len(PROFILES)):
        audit(index)
