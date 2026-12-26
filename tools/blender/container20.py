"""Generate one closed 20 ft AFM container with a ground-centred origin.

blender -b --factory-startup --python-exit-code 1 -P tools/blender/container20.py
"""
from pathlib import Path
import math
import sys
import bpy

LENGTH = 6.06
WIDTH = 2.44
HEIGHT = 2.59
RIBS_PER_SIDE = 19
BEVEL = 0.022
TRIANGLE_LIMIT = 1200
ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT))
from blender_rebuild_props import write_afm

PALETTE = {
    "base": (0.105, 0.245, 0.245),
    "side": (0.13, 0.31, 0.30),
    "rib": (0.15, 0.35, 0.33),
    "edge": (0.068, 0.16, 0.166),
    "dark": (0.044, 0.082, 0.084),
    "zinc": (0.41, 0.47, 0.44),
    "yellow": (0.73, 0.48, 0.18),
    "plate": (0.79, 0.76, 0.59),
}

def build():
    materials = {}
    for name, rgb in PALETTE.items():
        material = bpy.data.materials.new(name)
        material.diffuse_color = (*rgb, 1.0)
        materials[name] = material
    parts = []

    def box(at, size, tint, bevel=0.0):
        bpy.ops.mesh.primitive_cube_add(size=1.0, location=at)
        node = bpy.context.object
        node.scale = size
        bpy.ops.object.transform_apply(location=False, rotation=False, scale=True)
        node.data.materials.append(materials[tint])
        if bevel:
            edge = node.modifiers.new("One-segment bevel", "BEVEL")
            edge.width = bevel
            edge.segments = 1
            bpy.ops.object.modifier_apply(modifier=edge.name)
        parts.append(node)

    l, w, h = LENGTH, WIDTH, HEIGHT
    box((0, 0, h/2), (l-.04, w-.044, h-.08), "base", BEVEL)
    for side in (-1, 1):
        box((0, side*(w/2-.024), h/2), (l-.16, .028, h-.2), "side")
        for i in range(RIBS_PER_SIDE):
            x = (i/(RIBS_PER_SIDE-1)-.5)*(l-.40)
            box((x, side*(w/2-.012), h/2), (.066, .024, h-.24), "rib")
        for z in (.045, h-.045):
            box((0, side*(w/2-.034), z), (l, .068, .09), "edge", .011)
        for end in (-1, 1):
            box((end*(l/2-.043), side*(w/2-.043), h/2), (.086, .086, h), "edge", .011)
    for side in (-1, 1):
        y = side*(w/4-.016)
        box((l/2-.022, y, h/2), (.044, w/2-.094, h-.19), "side")
        for z in (.24, h-.25):
            box((l/2-.035, y, z), (.07, w/2-.11, .075), "edge")
        lock_y = y*.54
        box((l/2-.017, lock_y, h/2), (.034, .03, h-.35), "zinc")
        for z in (.38, h-.38):
            box((l/2-.014, lock_y, z), (.028, .096, .054), "dark")
        box((l/2-.012, lock_y+side*.055, 1.0), (.024, .138, .039), "zinc")
    box((l/2-.015, 0, h/2), (.03, .028, h-.18), "dark")
    box((l/2-.008, -.72, 1.91), (.016, .25, .105), "plate")
    box((l/2-.008, .75, .61), (.016, .16, .113), "yellow")
    for x in (-l/2+.39,l/2-.39):
        box((x, -w/2+.007, .29), (.171, .014, .099), "yellow")

    bpy.ops.object.select_all(action="DESELECT")
    for part in parts:
        part.select_set(True)
    bpy.context.view_layer.objects.active = parts[0]
    bpy.ops.object.join()
    node = bpy.context.object
    node.name = "Forest_Container20"
    bpy.context.scene.cursor.location = (0, 0, 0)
    bpy.ops.object.origin_set(type="ORIGIN_CURSOR")
    node.data.calc_loop_triangles()
    triangles = len(node.data.loop_triangles)
    if triangles > TRIANGLE_LIMIT:
        raise ValueError(f"{triangles} exceeds {TRIANGLE_LIMIT} triangles")
    actual = (LENGTH, WIDTH, HEIGHT)
    if not all(math.isclose(a, b, abs_tol=.001) for a, b in zip(node.dimensions, actual)):
        raise ValueError(f"Unexpected bounds {tuple(node.dimensions)}")
    write_afm(node, ROOT/"art"/"forest_container20.afm")
    print(f"CONTAINER_AFM_OK triangles={triangles} dims={tuple(node.dimensions)}")

if __name__ == "__main__":
    build()
