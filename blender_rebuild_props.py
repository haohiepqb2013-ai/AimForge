"""AimForge 19c348e | Blender 5.3 | Run Script in Object Mode.
CLI: blender -b --factory-startup --python-exit-code 1 -P blender_rebuild_props.py -- --export --afm --out ./AF_out
Creates a new collection per run. Never clears the scene. Export names are stable.
"""
import math
import struct
import sys
from pathlib import Path
import bpy

AUTO_EXPORT = False
WRITE_AFM = False  # optional flat vertex colours, no UV or PBR
OUTPUT = Path.home() / "AimForge_Props"
VARIANTS = True
args = sys.argv[sys.argv.index("--")+1:] if "--" in sys.argv else []
if "--out" in args:
    OUTPUT = Path(args[args.index("--out")+1]).expanduser().resolve()
AUTO_EXPORT |= "--export" in args
WRITE_AFM |= "--afm" in args

# sRGB, metallic, roughness
PALETTE = {
    "wood": ("B4703E", 0, .73), "oak": ("CA8952", 0, .69),
    "timber": ("794527", 0, .78), "metal": ("374650", .82, .39),
    "steel": ("778992", .56, .46), "concrete": ("939799", 0, .83),
    "reflector": ("FFB727", .15, .24), "roof": ("466471", .48, .48),
}
materials = {}


def material(key):
    if key not in materials:
        code, metal, rough = PALETTE[key]
        rgba = tuple((v/255.)**2.2 for v in bytes.fromhex(code)) + (1.,)
        m = bpy.data.materials.new("mat_"+key)
        m.diffuse_color = rgba
        if bpy.app.version < (5, 0, 0):
            m.use_nodes = True
        node = next(n for n in m.node_tree.nodes if n.type == 'BSDF_PRINCIPLED')
        for name, val in [('Base Color', rgba), ('Metallic', metal), ('Roughness', rough)]:
            node.inputs[name].default_value = val
        materials[key] = m
    return materials[key]


class Shape:
    """Right-handed Blender coordinates in metres, Z up. Profiles wound CCW."""
    def __init__(self):
        self.verts, self.faces, self.keys = [], [], []

    def prism(self, key, profile, a, b, axis=2, caps=(True, True)):
        assert a < b
        start = len(self.verts)
        n = len(profile)
        for t in (a, b):
            for u, v in profile:
                self.verts.append((u, v, t) if axis == 2 else (t, u, v))
        lo = list(range(start, start+n))
        hi = [i+n for i in lo]
        if caps[0]:
            self.faces.append(lo[::-1])
        if caps[1]:
            self.faces.append(hi)
        for i in range(n):
            self.faces.append([lo[i-1], lo[i], hi[i], hi[i-1]])
        self.keys.extend([key]*(len(self.faces)-len(self.keys)))

    def box(self, key, x, y, bottom, w, d, h, bevel=0):
        a, b, c = w/2, d/2, bevel
        assert 0 <= c < min(a,b)
        p = [(-a,-b),(a,-b),(a,b),(-a,b)]
        if c:
            p = [(-a+c,-b),(a-c,-b),(a,-b+c),(a,b-c),
                 (a-c,b),(-a+c,b),(-a,b-c),(-a,-b+c)]
        self.prism(key, [(x+u,y+v) for u,v in p], bottom, bottom+h)


def cargo(s, w, h, d, x=0, z=0, wood=True):
    foot, lid, post = (.13, .035, .086) if wood else (.04, .05, .105)
    span = h-foot-lid
    mid = z+foot
    if wood:
        for i in (-1,0,1):
            sink = .012 if z > 0 else 0.
            s.box("timber", x+i*.38*w, 0, z-sink, .17*w, d-.04, foot-.026+sink)
        s.box("oak", x, 0, mid-.032, w-.016, d-.016, .042, .012)
    else:
        s.box("metal", x, 0, z, w-.012, d-.012, foot+.012, .026)
    s.box("timber" if wood else "metal", x, 0, mid, w-.082, d-.082, span)
    s.box("oak" if wood else "steel", x, 0, z+h-lid-.008, w-.012, d-.012, lid+.008, .023)
    for i in (-1,1):
        for j in (-1,1):
            s.box("wood" if wood else "metal", x+i*(w-post)/2, j*(d-post)/2,
                  mid+.003, post, post, span-.006, .011)
    for swapped, length, depth in ((False,w,d),(True,d,w)):
        run = length-2*post-.008
        count = max(2, round(run/(.26 if wood else .68)))
        for side in (-1,1):
            def strip(key, u, recess, bottom, width, thick, height):
                v = side*(depth/2-recess-thick/2)
                a,b,l,t = (v,u,thick,width) if swapped else (u,v,width,thick)
                s.box(key, x+a, b, bottom, l, t, height)
            for k in range(count):
                strip(("wood","oak")[k%2] if wood else "steel",
                      run*((k+.5)/count-.5), .016, mid+.012,
                      run/count-.008, .031, span-.024)
            for f in ((.21,.79) if wood else (.11,.89)):
                strip("metal", 0, 0, mid+span*f-.03, run, .021, .06)
            if not wood:
                for k in range(1,count):
                    strip("metal",run*(k/count-.5),.002,mid+.11*span+.035,
                          .041,.022,span*.78-.07)


def jersey(s, w, h, d):
    # Extrude across X. Cut the two through-slots into the bottom outline.
    r = d/2
    cut = .115
    upper = [(r,.22),(.33*d,.35),(.195*d,.55),(.195*d,h-.024),
             (.195*d-.024,h)]
    def section(bottom):
        return [(-r,bottom),(r,bottom)]+upper+[(-y,z) for y,z in reversed(upper)]
    xs = [-w/2,-.79,-.49,.49,.79,w/2]
    for i,(a,b) in enumerate(zip(xs,xs[1:])):
        s.prism("concrete", section(cut if i%2 else 0), a,b,0,(i==0,i==4))
    for i,t in enumerate(xs[1:-1]):
        face = [(t,-r,0),(t,r,0),(t,r,cut),(t,-r,cut)]
        start = len(s.verts)
        s.verts.extend(face if i%2==0 else face[::-1])
        s.faces.append(list(range(start,start+4)))
        s.keys.append("concrete")
    for i in (-1,1):
        for j in (-1,1):
            s.box("reflector", i*.38*w,j*(.195*d+.006),.76*h,.09*w,.018,.16*h,.004)


def fence(s,w,h,d):
    # map_geometry.gd rail(mesh=true): same SHOT bars, no opaque quad.
    bars, rows = math.ceil(w/.31), math.ceil(h/.34)
    for i in range(bars+1):
        t = .052 if i%6 == 0 else .016
        s.box("metal", w*(i/bars-.5),0,0,t,t,h-.005)
    for i in range(1,rows+1):
        t = .069 if i == rows else .014
        s.box("steel",0,0,h*i/rows-t,w,t,t)


def carport(s,w,h,d):
    roof = h-.2
    for i in (-1,1):
        for j in (-1,1):
            x,y = .45*w*i,.45*d*j
            s.box("concrete",x,y,0,.06*w,.06*d,.24,.018)
            s.box("metal",x,y,.23,.06*w-.024,.06*d-.024,roof-.21,.018)
            s.box("reflector",x,y,.68,.06*w,.06*d,.085,.012)
    for j in range(-2,3):
        s.box("metal",0,j*.225*d,roof,w-.02,.115,.112)
    s.box("roof",0,0,roof+.10,w,d-.04,.055)
    for side in (-1,1):
        s.box("steel",0,side*(d/2-.018),roof+.012,w-.008,.036,.158)
    # Connected trapezoidal corrugations, all inside the roof collision.
    n = round(w/.23)
    for i in range(n):
        x = (i+.5)*w/n-w/2
        s.prism("steel",[(x-.055,roof+.15),(x+.055,roof+.15),
                         (x+.026,h),(x-.026,h)],-d/2+.06,d/2-.06,0)
        # Map local (extrusion, profile x, z) to (x, -extrusion, z).
        s.verts[-8:] = [(v,-u,z) for u,v,z in s.verts[-8:]]


def stack(s,w,h,d):
    cargo(s,w,h/2,d)
    cargo(s,w*.49,h/2,d,-w*.19,h/2)


def steel(s,w,h,d):
    cargo(s,w,h,d,wood=False)


def write_afm(obj, path):
    """Godot main.art: little-endian positions, linear RGBA and clockwise triangles."""
    mesh = obj.data
    mesh.calc_loop_triangles()
    ids, verts, colors, idx = {}, [], [], []
    for tri in mesh.loop_triangles:
        for vi in reversed(tri.vertices):
            key = vi, tri.material_index
            if key not in ids:
                ids[key] = len(ids)
                x,y,z = mesh.vertices[vi].co
                verts.append((x,z,-y))
                colors.append(tuple(mesh.materials[key[1]].diffuse_color))
            idx.append(ids[key])
    with path.open("wb") as f:
        f.write(struct.pack("<II",len(verts),len(idx)))
        for v in verts:
            f.write(struct.pack("<3f",*v))
        for c in colors:
            f.write(struct.pack("<4f",*c))
        f.write(struct.pack("<%dI"%len(idx),*idx))


def build(name, fn, size, offset, root):
    s = Shape()
    fn(s,*size)
    mesh = bpy.data.meshes.new(name)
    mesh.from_pydata(s.verts,[],s.faces)
    mesh.update()
    if mesh.validate():
        raise ValueError(name+" invalid mesh")
    slots = list(dict.fromkeys(s.keys))
    for key in slots:
        mesh.materials.append(material(key))
    for poly,key in zip(mesh.polygons,s.keys):
        poly.material_index = slots.index(key)
        assert poly.area > 1e-9
    col = bpy.data.collections.new("AF "+name)
    root.children.link(col)
    ob = bpy.data.objects.new(name,mesh)
    col.objects.link(ob)
    ob["game_whd_m"] = list(size)
    bpy.ops.object.select_all(action="DESELECT")
    ob.select_set(True)
    bpy.context.view_layer.objects.active = ob
    bpy.ops.object.mode_set(mode="EDIT")
    try:
        bpy.ops.mesh.select_all(action="SELECT")
        bpy.ops.uv.smart_project(angle_limit=math.radians(58), island_margin=.003)
    finally:
        bpy.ops.object.mode_set(mode="OBJECT")
    assert mesh.uv_layers.active
    # Check actual bounds, including the end bars of the projectile mesh.
    w,h,d = size
    limits = [(-w/2,w/2),(-d/2,d/2),(0,h)]
    if fn == fence:
        end = .026 if math.ceil(w/.31)%6 == 0 else .008
        limits[:2] = [(-w/2-.026,w/2+end),(-.0345,.0345)]
    for axis,(a,b) in enumerate(limits):
        values = [v.co[axis] for v in mesh.vertices]
        assert abs(min(values)-a)<1e-5 and abs(max(values)-b)<1e-5, name
    mesh.calc_loop_triangles()
    print("AF", name, len(mesh.loop_triangles), "triangles")
    if WRITE_AFM:
        write_afm(ob, OUTPUT/("af_"+name+".afm"))
    if AUTO_EXPORT:
        status = bpy.ops.export_scene.gltf(filepath=str(OUTPUT/(name+".glb")),
            export_format="GLB", use_selection=True, export_yup=True,
            export_texcoords=True, export_normals=True, export_materials="EXPORT")
        if "FINISHED" not in status:
            raise RuntimeError(name+" export failed")
    ob.location = offset


def main():
    if bpy.context.mode != 'OBJECT' or abs(bpy.context.scene.unit_settings.scale_length-1)>.00001:
        raise RuntimeError("Use Object Mode and Unit Scale 1.0")
    if AUTO_EXPORT or WRITE_AFM:
        OUTPUT.mkdir(parents=True,exist_ok=True)
    root = bpy.data.collections.new("AimForge | Stage 2")
    bpy.context.scene.collection.children.link(root)
    jobs = [
        ("crate_stack",stack,(2.4,2.05,1.3)),
        ("steel_box",steel,(4,1.2,1.2)),
        ("jersey",jersey,(3,.94,.64)),
        ("fence_b40",fence,(7,2.1,.09)),
        ("carport",carport,(8,3.5,7))]
    if VARIANTS:
        jobs += [("steel_box_135",steel,(4,1.35,1.2)),
                 ("wire",fence,(5,2.1,.09)),("carport_default",carport,(7,3.5,5)),
                 ("crate_yaw20",cargo,(3,1.12,1.1)),("crate_110",cargo,(3,1.1,1.2))]
    old = bpy.context.selected_objects[:]
    active = bpy.context.view_layer.objects.active
    try:
        for i,(name,fn,size) in enumerate(jobs):
            build(name,fn,size,((i%5-2)*10,6+10*(i//5),0),root)
    finally:
        bpy.ops.object.select_all(action="DESELECT")
        for ob in old:
            ob.select_set(True)
        bpy.context.view_layer.objects.active = active


if __name__ == "__main__":
    main()
