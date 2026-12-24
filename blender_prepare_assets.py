"""AimForge asset staging | Blender 5.3.
Run in a fresh Blender session or use --background and --config.
Only creates a separate staging scene. Never edits the source GLBs.
"""
import bpy
import json
import math
import re
import sys
from pathlib import Path
from mathutils import Matrix, Vector, Euler

CONFIG = ""  # In Blender Scripting, set this to an absolute JSON filename.
REQUIRED = ("Muzzle", "EjectPort", "LeftHandIK")
MOVING = ("Slide", "Bolt", "Magazine", "Trigger")
OPTIONAL = ("RightGrip", "LeftGrip", "ADS", "LeftElbowPole")


def require(condition, message):
    if not condition:
        raise ValueError(message)


def logical(obj):
    return re.sub(r"\.\d{3}$", "", obj.name)


def unique(objects):
    out = {}
    for obj in objects:
        name = logical(obj)
        require(name not in out, "Ambiguous object name: " + name)
        out[name] = obj
    return out


def update():
    bpy.context.view_layer.update()


def near(a, b, tol=1e-4):
    return max(abs(a[i][j]-b[i][j]) for i in range(4) for j in range(4)) <= tol


def imported(path):
    require(path.is_file() and path.suffix.lower() == ".glb",
            "Expected a GLB file: " + str(path))
    before = set(bpy.data.objects)
    result = bpy.ops.import_scene.gltf(filepath=str(path))
    require("FINISHED" in result, "Import failed")
    update()
    created=[o for o in set(bpy.data.objects)-before if o.name in bpy.context.scene.objects]
    helpers={b.custom_shape for o in created if o.type=="ARMATURE"
             for b in o.pose.bones if b.custom_shape}
    return [o for o in created if o not in helpers]


def empty(name, frame, collection, parent=None):
    node = bpy.data.objects.new(name, None)
    collection.objects.link(node)
    node.empty_display_size = .045
    node.parent = parent
    node.matrix_world = frame
    update()
    return node


def rigid_frame(matrix):
    loc, rot, scale = matrix.decompose()
    require(all(v > 0 for v in scale), "Mirrored marker/frame needs manual alignment")
    return Matrix.Translation(loc) @ rot.to_matrix().to_4x4()


def alignment(cfg):
    p = cfg.get("alignment", {})
    size = float(p.get("scale", 1.))
    require(math.isfinite(size) and size > 0, "alignment.scale must be positive")
    return (Matrix.Translation(Vector(p.get("translation_m", [0,0,0]))) @
            Euler(tuple(math.radians(v) for v in p.get("rotation_deg", [0,0,0]))).to_matrix().to_4x4() @
            Matrix.Scale(size, 4))


def principled(mat):
    require(mat is not None, "Empty material slot")
    if not mat.node_tree:
        mat.use_nodes = True
    tree = mat.node_tree
    outputs = [n for n in tree.nodes if n.type == "OUTPUT_MATERIAL" and n.is_active_output]
    require(len(outputs) == 1, "Expected one active Material Output: " + mat.name)
    link = outputs[0].inputs["Surface"].links
    require(len(link) == 1 and link[0].from_node.type == "BSDF_PRINCIPLED",
            "Bake unsupported/custom shader to a Principled material: " + mat.name)
    return tree, link[0].from_node


def texture(tree, path, colorspace, label):
    require(path.is_file(), "Missing texture: " + str(path))
    # Separate data blocks for color and non-color use of the same source.
    img = bpy.data.images.load(str(path), check_existing=False)
    img.colorspace_settings.name = colorspace
    n = tree.nodes.new("ShaderNodeTexImage")
    n.image = img
    n.label = label
    n.location = (-680, 340-len(tree.nodes)*45)
    return n


def source_images(node, seen=None):
    seen = set() if seen is None else seen
    if node in seen:
        return []
    seen.add(node)
    if node.type == "TEX_IMAGE":
        require(node.image is not None, "Missing image on " + node.name)
        # Blender loads external textures lazily. Touch the pixels before checking.
        require(len(node.image.pixels)>0 and node.image.has_data,
                "Missing or unreadable image on "+node.name)
        return [node.image]
    return [image for socket in node.inputs for link in socket.links
            for image in source_images(link.from_node, seen)]


def validate_material(mat):
    tree, bsdf = principled(mat)
    for channel, expected in (("Base Color", "sRGB"), ("Metallic", "Non-Color"),
                              ("Roughness", "Non-Color"), ("Normal", "Non-Color")):
        sock = bsdf.inputs[channel]
        if not sock.is_linked:
            print("PBR", mat.name, channel, "constant (no texture)")
            continue
        node = sock.links[0].from_node
        if channel == "Normal":
            require(node.type == "NORMAL_MAP" and node.space == "TANGENT",
                    mat.name + ": Normal must use tangent-space Normal Map")
            require(node.inputs["Color"].is_linked and
                    node.inputs["Color"].links[0].from_node.type == "TEX_IMAGE",
                    mat.name + ": Normal Map needs an image")
        elif channel == "Base Color":
            require(node.type == "TEX_IMAGE", mat.name + ": bake Base Color shader first")
        else:
            require(node.type in ("TEX_IMAGE", "SEPARATE_COLOR", "SEPRGB"),
                    mat.name + ": bake metallic/roughness shader first")
            if node.type in ("SEPARATE_COLOR", "SEPRGB"):
                require(node.inputs[0].is_linked and node.inputs[0].links[0].from_node.type == "TEX_IMAGE",
                        mat.name + ": packed data must come from image")
        imgs = source_images(node)
        require(bool(imgs), mat.name + ": image missing for " + channel)
        for img in imgs:
            require(img.colorspace_settings.name == expected,
                    mat.name + ": " + channel + " expected " + expected + " on " + img.name)
        print("PBR", mat.name, channel, ", ".join(i.name for i in imgs))


def configure_material(mat, maps, base):
    tree, bsdf = principled(mat)
    for key, socket, space in (("base_color", "Base Color", "sRGB"),
                               ("metallic", "Metallic", "Non-Color"),
                               ("roughness", "Roughness", "Non-Color")):
        if key not in maps:
            continue
        value = maps[key]
        if isinstance(value, (float, int, list)):
            require((key == "base_color" and isinstance(value, list) and len(value)==4) or
                    (key != "base_color" and isinstance(value,(float,int))), "Invalid factor " + key)
            require(all(0 <= v <= 1 for v in value) if isinstance(value,list) else 0<=value<=1,
                    "PBR factor must be 0..1")
            for link in list(bsdf.inputs[socket].links):
                tree.links.remove(link)
            bsdf.inputs[socket].default_value = value
        else:
            n = texture(tree, base / value, space, socket)
            tree.links.new(n.outputs["Color"], bsdf.inputs[socket])
    if "orm" in maps:
        require("metallic" not in maps and "roughness" not in maps, "Use ORM or separate M/R maps")
        n = texture(tree, base/maps["orm"], "Non-Color", "ORM: R=AO G=Roughness B=Metallic")
        sep = tree.nodes.new("ShaderNodeSeparateColor")
        sep.mode = "RGB"
        tree.links.new(n.outputs["Color"], sep.inputs["Color"])
        tree.links.new(sep.outputs["Green"], bsdf.inputs["Roughness"])
        tree.links.new(sep.outputs["Blue"], bsdf.inputs["Metallic"])
        # Preserve AO in the glTF exporter's recognized settings group.
        group = bpy.data.node_groups.get("glTF Material Output")
        if not group:
            group = bpy.data.node_groups.new("glTF Material Output", "ShaderNodeTree")
            group.interface.new_socket(name="Occlusion", in_out="INPUT", socket_type="NodeSocketFloat")
            group.nodes.new("NodeGroupInput")
        ao = tree.nodes.new("ShaderNodeGroup")
        ao.node_tree = group
        tree.links.new(sep.outputs["Red"], ao.inputs["Occlusion"])
    if "normal" in maps:
        require(maps.get("normal_format","OpenGL")=="OpenGL",
                "Convert DirectX normal to OpenGL (+Y) first")
        n = texture(tree, base/maps["normal"], "Non-Color", "OpenGL tangent normal")
        normal = tree.nodes.new("ShaderNodeNormalMap")
        normal.space = "TANGENT"
        normal.inputs["Strength"].default_value = float(maps.get("normal_strength",1))
        tree.links.new(n.outputs["Color"], normal.inputs["Color"])
        tree.links.new(normal.outputs["Normal"], bsdf.inputs["Normal"])
    validate_material(mat)


def pbr(objects, cfg, base):
    specs = cfg.get("materials", {})
    found = set()
    checked = set()
    faces = 0
    for obj in objects:
        if obj.type != "MESH":
            continue
        faces += len(obj.data.polygons)
        if not obj.data.materials:
            mat = bpy.data.materials.new(logical(obj)+"_material")
            if not mat.node_tree:
                mat.use_nodes=True
            obj.data.materials.append(mat)
        for mat in obj.data.materials:
            require(mat is not None, "Missing material slot: "+obj.name)
            if mat not in checked:
                name = mat.name if mat.name in specs else re.sub(r"\.\d{3}$","",mat.name)
                if name in specs:
                    found.add(name)
                configure_material(mat, specs.get(name, {}), base)
                checked.add(mat)
            _, bsdf = principled(mat)
            if any(bsdf.inputs[k].is_linked for k in ["Base Color","Normal","Metallic","Roughness"]):
                require(bool(obj.data.uv_layers.active), "Missing UV: "+obj.name)
    require(not set(specs)-found, "Unknown material names: "+str(sorted(set(specs)-found)))
    print("MATERIALS",len(checked),"FACES",faces)


def bake_mesh(src, result, world, frame, evaluated):
    if evaluated:
        deps = bpy.context.evaluated_depsgraph_get()
        mesh = bpy.data.meshes.new_from_object(src.evaluated_get(deps),
                                                preserve_all_data_layers=True, depsgraph=deps)
    else:
        require(src.data.shape_keys is None, "Bake shape keys separately: "+src.name)
        mesh = src.data.copy()
    local = frame.inverted() @ world
    require(abs(local.to_3x3().determinant())>1e-10, "Zero scale: "+src.name)
    mesh.transform(local)
    if local.to_3x3().determinant()<0:
        mesh.flip_normals()
    mesh.update()
    obj = bpy.data.objects.new(result,mesh)
    return obj


def rename_sources(objects):
    for i,obj in enumerate(objects):
        obj.name = "__AF_source_"+str(i)+"_"+obj.name


def weapon(reference, replacement, collection, cfg, align):
    required = list(REQUIRED)+["Magazine"]
    action = "Slide" if "Slide" in reference else "Bolt"
    required.append(action)
    require(all(n in reference for n in required), "Reference missing markers / moving parts")
    frames = {n:rigid_frame(reference[n].matrix_world.copy())
              for n in list(REQUIRED)+list(MOVING)+list(OPTIONAL) if n in reference}
    # Existing marker frames are authoritative. New optional calibration markers
    # can be supplied by artist in the aligned replacement GLB.
    for n in OPTIONAL:
        if n not in frames and n in replacement:
            frames[n]=rigid_frame(align @ replacement[n].matrix_world)
    sources = {n:o for n,o in replacement.items() if o.type=="MESH"}
    require(sources, "Replacement contains no meshes")
    bindings = cfg.get("bindings",{})
    require(not set(bindings)-set(sources), "Unknown mesh in bindings")
    rename_sources(list(reference.values())+list(replacement.values()))
    root = empty("WeaponRoot", Matrix.Identity(4),collection)
    anchors = {n:empty(n,frame,collection,root) for n,frame in frames.items()}
    counts={n:0 for n in MOVING}
    out=[root]+list(anchors.values())
    for name,src in sorted(sources.items()):
        target=bindings.get(name,name if name in MOVING else "WeaponRoot")
        require(target=="WeaponRoot" or target in anchors and target in MOVING,
                "Unknown moving part for "+name+": "+str(target))
        parent=root if target=="WeaponRoot" else anchors[target]
        obj=bake_mesh(src,name if name not in anchors else name+"_Mesh",
                      align@src.matrix_world,parent.matrix_world.copy(),True)
        collection.objects.link(obj)
        obj.parent=parent
        obj.matrix_parent_inverse=Matrix.Identity(4)
        obj.matrix_basis=Matrix.Identity(4)
        out.append(obj)
        if target in counts:counts[target]+=1
    for n in [action,"Magazine"]:
        require(counts[n]>0,"Map at least one replacement mesh to "+n)
    update()
    for n,frame in frames.items():
        require(near(anchors[n].matrix_world,frame),"Socket moved: "+n)
    # Report overall geometry envelope; do not silently resize/relocate sockets.
    def bounds(items):
        coords=[o.matrix_world @ Vector(v) for o in items if o.type=="MESH" for v in o.bound_box]
        return [(min(p[i] for p in coords),max(p[i] for p in coords)) for i in range(3)]
    old_box,new_box=bounds(reference.values()),bounds(out)
    print("BOUNDS_BLENDER_XYZ_m",old_box,new_box)
    if any(abs(b-a)>0.05 for aa,bb in zip(old_box,new_box) for a,b in zip(aa,bb)):
        msg="Geometry envelope differs by > 5 cm. Check Muzzle, sights and grip in side view."
        if cfg.get("strict_dimensions",False):raise ValueError(msg)
        print("REVIEW",msg)
    print("WEAPON SOCKETS", [(n, tuple(round(x,5) for x in anchors[n].matrix_world.translation)) for n in REQUIRED])
    return out


def character(reference, replacement, collection, cfg, align):
    rigs=[o for o in reference.values() if o.type=="ARMATURE"]
    require(len(rigs)==1,"Reference needs one armature")
    rig=rigs[0]
    require(near(rig.matrix_world,Matrix.Identity(4)),
            "Reference armature transform must be identity; do not apply rig transforms blindly")
    bone_names={b.name for b in rig.data.bones}
    before={b.name:b.matrix_local.copy() for b in rig.data.bones}
    require(len(bone_names)==17,"Expected AimForge 17-bone reference")
    rig.animation_data_clear()
    rig.data.pose_position="REST"
    bindings=cfg.get("bindings",{})
    sources={n:o for n,o in replacement.items() if o.type=="MESH"}
    require(sources,"Replacement contains no mesh")
    require(not set(bindings)-set(sources),"Unknown mesh in bindings")
    # Store exact source names before releasing Blender's global name pool.
    rename_sources(list(reference.values())+list(replacement.values()))
    out_rig=bpy.data.objects.new("Armature",rig.data.copy())
    collection.objects.link(out_rig)
    out_rig.data.pose_position="REST"
    for src_rig in replacement.values():
        if src_rig.type=="ARMATURE":
            src_rig.animation_data_clear()
            src_rig.data.pose_position="REST"
    update()
    out=[out_rig]
    for name,src in sorted(sources.items()):
        bind=bindings.get(name)
        if bind is None and src.parent_type=="BONE":
            bind=src.parent_bone
        if bind is not None:
            require(bind in bone_names,"Unknown bone: "+str(bind))
            frame=out_rig.matrix_world @ out_rig.data.bones[bind].matrix_local
            obj=bake_mesh(src,name,align@src.matrix_world,frame,True)
            collection.objects.link(obj)
            obj.parent=out_rig
            obj.parent_type="BONE"
            obj.parent_bone=bind
            obj.matrix_world=frame
            update()
        else:
            mods=[m for m in src.modifiers if m.type=="ARMATURE" and m.object]
            require(len(mods)==1 and len(src.modifiers)==1,
                    "Skinned mesh must have one Armature modifier, or specify rigid bone binding: "+name)
            source_rig=mods[0].object
            require({b.name for b in source_rig.data.bones}==bone_names,
                    "Retarget replacement bones/weights first: "+name)
            for bone in source_rig.data.bones:
                require(near(align@source_rig.matrix_world@bone.matrix_local,before[bone.name],.001),
                        "Bind pose differs at "+bone.name+"; retarget in Blender first")
            obj=bake_mesh(src,name,align@src.matrix_world,Matrix.Identity(4),False)
            collection.objects.link(obj)
            obj.parent=out_rig
            for vg in src.vertex_groups:
                obj.vertex_groups.new(name=vg.name)
            for v in src.data.vertices:
                weights=[g for g in v.groups if src.vertex_groups[g.group].name in bone_names and g.weight>1e-5]
                require(weights,"Unweighted vertex in "+name)
                weights=sorted(weights,key=lambda g:g.weight,reverse=True)[:4]
                total=sum(g.weight for g in weights)
                for g in weights:
                    obj.vertex_groups[g.group].add([v.index],g.weight/total,"REPLACE")
            mod=obj.modifiers.new("AimForgeRig","ARMATURE")
            mod.object=out_rig
        out.append(obj)
    out_rig.data.pose_position="POSE"
    update()
    require(all(near(out_rig.data.bones[n].matrix_local,m) for n,m in before.items()),"Rest pose changed")
    # Rigid-only models still need a skin to keep the armature in glTF.
    # Require at least one real skinned mesh, like the current Belt.
    require(any(o.type=="MESH" and any(m.type=="ARMATURE" for m in o.modifiers) for o in out),
            "At least one weighted mesh is required for a skinned GLB")
    print("CHARACTER BONES",sorted(bone_names))
    return out


def glb_doc(path):
    import struct
    data=path.read_bytes()
    magic,ver,total,n,kind=struct.unpack_from("<4s4I",data)
    require(magic==b"glTF" and ver==2 and total==len(data) and kind==0x4e4f534a,"Invalid GLB")
    return json.loads(data[20:20+n])


def main(config):
    config=Path(config).expanduser().resolve()
    cfg=json.loads(config.read_text(encoding="utf-8-sig"))
    base=config.parent
    mode=cfg.get("mode")
    require(mode in ("weapon","character"),"mode must be weapon or character")
    ref=(base/cfg["reference"]).resolve()
    src=(base/cfg["replacement"]).resolve()
    output=(base/cfg["output"]).resolve()
    require(output.suffix.lower()==".glb" and output not in (ref,src),"Output must be a separate GLB")
    require(not output.exists() or cfg.get("overwrite",False),"Output already exists")
    scene=bpy.data.scenes.new("AF_Asset_Staging")
    bpy.context.window.scene=scene
    scene.unit_settings.system="METRIC"
    scene.unit_settings.scale_length=1.
    ref_objs=imported(ref)
    ref_map=unique(ref_objs)
    new_objs=imported(src)
    new_map=unique(new_objs)
    collection=bpy.data.collections.new("AF_Export")
    scene.collection.children.link(collection)
    objects=(weapon if mode=="weapon" else character)(ref_map,new_map,collection,cfg,alignment(cfg))
    # Delete only source objects imported into the isolated staging scene.
    for obj in ref_objs+new_objs:
        bpy.data.objects.remove(obj,do_unlink=True)
    pbr(objects,cfg,base)
    bpy.ops.object.select_all(action="DESELECT")
    for obj in objects:obj.select_set(True)
    bpy.context.view_layer.objects.active=objects[0]
    output.parent.mkdir(parents=True,exist_ok=True)
    temp=output.with_name(output.stem+".staging.glb")
    require(not temp.exists(),"Remove previous partial .staging.glb first")
    result=bpy.ops.export_scene.gltf(filepath=str(temp),export_format="GLB",
        use_selection=True,export_yup=True,export_normals=True,export_tangents=True,
        export_texcoords=True,export_materials="EXPORT",export_animations=False,
        export_skins=True,export_def_bones=False,export_all_influences=False)
    require("FINISHED" in result,"GLB export failed")
    doc=glb_doc(temp)
    names=[n.get("name","") for n in doc["nodes"]]
    checks=list(REQUIRED)+["Magazine","Slide" if "Slide" in ref_map else "Bolt"] if mode=="weapon" else [
        b.name for b in objects[0].data.bones]
    require(all(names.count(n)==1 for n in checks),"Export lost or duplicated required marker / bone")
    if mode=="character":
        joint_names={names[k] for skin in doc.get("skins",[]) for k in skin["joints"]}
        require(set(checks)<=joint_names,"Exported skin lost bones")
    temp.replace(output)
    print("AF_EXPORT_OK",output,len(doc.get("meshes",[])),len(doc.get("materials",[])))


if __name__=="__main__":
    args=sys.argv[sys.argv.index("--")+1:] if "--" in sys.argv else []
    path=args[args.index("--config")+1] if "--config" in args else CONFIG
    require(bool(path),"Set CONFIG or pass -- --config <manifest.json>")
    main(path)


