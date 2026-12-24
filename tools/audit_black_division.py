"""Record Black Division's original joint map and mesh-derived inspection points."""
import json
from collections import Counter

import numpy as np

from prepare_soldier_skins import FILES, ROOT, SOURCE, canonical, read, values


def main():
    doc, binary = read(SOURCE / f"{FILES[0]}.glb")
    skin = doc["skins"][0]
    joints = skin["joints"]
    names = [doc["nodes"][node]["name"] for node in joints]
    parents = {child: parent for parent, node in enumerate(doc["nodes"]) for child in node.get("children", [])}
    inverse_binds = values(doc, binary, skin["inverseBindMatrices"]).reshape(-1, 4, 4).transpose(0, 2, 1)
    rest = np.linalg.inv(inverse_binds)
    passive = {"ValveBiped.Bip01_Spine1_08", "ValveBiped.Bip01_Spine2_09"}
    mapping = {
        name: label for name in names
        if name not in passive and "_end_" not in name and (label := canonical(name))
    }
    if any(count > 1 for count in Counter(mapping.values()).values()):
        raise ValueError("Duplicate motion assignment")
    if mapping.get("ValveBiped.Bip01_Spine4_010") != "Chest":
        raise ValueError("Expected chest parent of both clavicles")
    reverse = {label: names.index(name) for name, label in mapping.items()}
    meshes = {}
    equipment = []
    for node in doc["nodes"]:
        if node.get("skin") != 0:
            continue
        for primitive in doc["meshes"][node["mesh"]]["primitives"]:
            material = doc["materials"][primitive["material"]]["name"]
            attr = primitive["attributes"]
            vertices = values(doc, binary, attr["POSITION"])
            meshes[node["name"]] = vertices
            indices = values(doc, binary, attr["JOINTS_0"])
            weights = values(doc, binary, attr["WEIGHTS_0"])
            totals = np.bincount(indices.ravel(), weights=weights.ravel(), minlength=len(names))
            equipment.append({
                "mesh": node["name"], "material": material,
                "influences": {names[i]: round(float(totals[i] / totals.sum()), 3)
                               for i in np.argsort(totals)[::-1] if totals[i] > .01 * totals.sum()},
            })

    def marker(label, group, joint, point):
        idx = reverse[joint]
        local = inverse_binds[idx] @ np.append(point, 1.)
        return {"name": label, "group": group, "bone": names[idx], "offset": local[:3].round(5).tolist()}

    markers = []
    for mesh, label, bone in [
        ("Object_84", "Mũ", "Head"), ("Object_82", "Đế kính", "Head"),
        ("Object_81", "Kính", "Head"), ("Object_92", "Tai nghe", "Head"),
        ("Object_97", "Áo giáp", "Chest"), ("Object_98", "Túi áo", "Chest"),
        ("Object_102", "Đai", "Hips"),
    ]:
        v = meshes[mesh]
        markers.append(marker(label, "gear", bone, (v.min(0) + v.max(0)) * .5))
    for side, sign in [("Left", 1), ("Right", -1)]:
        suffix = "T" if sign == 1 else "P"
        wrist, knuckle = (rest[reverse[side + key], :3, 3] for key in ("Hand", "HandMiddle1"))
        markers.append(marker(f"Lòng bàn tay {suffix}", "hand", side+"Hand", wrist * .4 + knuckle * .6))
        sole = meshes["Object_100"]
        sole = sole[(sole[:, 0] * sign > 0) & (sole[:, 1] < .45)]
        for label, joint, end in [("Gót", "Foot", np.min), ("Mũi", "ToeBase", np.max)]:
            edge = end(sole[:, 2])
            window = sole[np.abs(sole[:, 2] - edge) < 1.5]
            point = np.median(window, axis=0)
            point[1] = np.min(window[:, 1])
            markers.append(marker(f"{label} {suffix}", "sole", side+joint, point))

    profile = {
        "source": FILES[0]+".glb",
        "joints": [{"name": name, "parent": doc["nodes"][parents[node]]["name"] if node in parents else "",
                    "motion": mapping.get(name, ""), "role": "motion" if name in mapping else
                    ("terminal" if "_end_" in name else "follows parent")}
                   for name, node in zip(names, joints)],
        "aliases": mapping, "markers": markers, "equipment": equipment,
        "hidden_alternatives": ["Object_90", "Object_94", "Object_95"],
    }
    path = ROOT / "art" / "rig_profiles" / "black_division.json"
    path.parent.mkdir(parents=True, exist_ok=True)
    path.write_text(json.dumps(profile, ensure_ascii=False, indent=2)+"\n", encoding="utf8")
    print(f"{len(joints)} joints, {len(mapping)} motion mappings, {len(equipment)} meshes, {len(markers)} markers")


if __name__ == "__main__":
    main()
