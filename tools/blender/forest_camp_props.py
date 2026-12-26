"""Build the Forest Night sandbag line and watchtower with Blender 5.3.

blender -b --factory-startup --python-exit-code 1 -P tools/blender/forest_camp_props.py
"""
from pathlib import Path
import math
import sys

import bpy

ROOT = Path(__file__).resolve().parents[2]
sys.dont_write_bytecode = True
sys.path.insert(0, str(ROOT))
from blender_rebuild_props import write_afm

BAG_LENGTH, BAG_WIDTH, BAG_HEIGHT = 3.20, .56, .96
TOWER_WIDTH, TOWER_DEPTH, TOWER_HEIGHT = 4.0, 4.0, 7.0
TOWER_DECK = 4.69
PALETTE = {
    "sand": (.36, .29, .155),
    "olive": (.29, .29, .145),
    "light": (.44, .38, .22),
    "wood": (.27, .16, .092),
    "wood_light": (.39, .255, .15),
    "beams": (.21, .126, .076),
    "roof": (.12, .19, .162),
    "edge": (.085, .11, .087),
}

def materials():
    result = {}
    for name, rgb in PALETTE.items():
        material = bpy.data.materials.new(name)
        material.diffuse_color = (*rgb, 1.0)
        result[name] = material
    return result

def box(parts, mats, center, dimensions, tint, bevel=0.0):
    bpy.ops.mesh.primitive_cube_add(size=1.0, location=center)
    node = bpy.context.object
    node.scale = dimensions
    bpy.ops.object.transform_apply(location=False, rotation=False, scale=True)
    node.data.materials.append(mats[tint])
    if bevel:
        edge = node.modifiers.new("Soft edges", "BEVEL")
        edge.width = bevel
        edge.segments = 1
        bpy.ops.object.modifier_apply(modifier=edge.name)
    parts.append(node)
    return node

def finish(parts, name, size, cap):
    bpy.ops.object.select_all(action="DESELECT")
    for part in parts:
        part.select_set(True)
    bpy.context.view_layer.objects.active = parts[0]
    bpy.ops.object.join()
    node = bpy.context.object
    node.name = name
    bpy.context.scene.cursor.location = (0, 0, 0)
    bpy.ops.object.origin_set(type="ORIGIN_CURSOR")
    node.data.calc_loop_triangles()
    count = len(node.data.loop_triangles)
    if count > cap or not all(math.isclose(a, b, abs_tol=.001) for a, b in zip(node.dimensions, size)):
        raise ValueError((name, count, tuple(node.dimensions)))
    write_afm(node, ROOT/"art"/f"{name}.afm")
    print(f"{name} triangles={count} dimensions={tuple(node.dimensions)}")

def sandbags(mats):
    parts = []
    row_height = BAG_HEIGHT/3
    for row, count in enumerate((5, 6, 5)):
        bag_length = BAG_LENGTH/count
        for index in range(count):
            x = -BAG_LENGTH/2+(index+.5)*bag_length
            color = ("sand", "olive", "light")[(index*2+row)%3]
            box(parts, mats, (x, 0, (row+.5)*row_height),
                (bag_length, BAG_WIDTH, row_height), color, .065)
    finish(parts, "forest_sandbag", (BAG_LENGTH, BAG_WIDTH, BAG_HEIGHT), 900)

def tower(mats):
    parts = []
    for x in (-1.78, 1.78):
        for y in (-1.78, 1.78):
            box(parts, mats, (x,y,TOWER_DECK/2), (.24,.24,TOWER_DECK), "beams", .023)
            box(parts, mats, (x,y,5.78), (.18,.18,2.18), "beams", .018)
    box(parts, mats, (0,0,TOWER_DECK-.12),(3.94,3.94,.24),"wood",.023)
    box(parts, mats, (0,0,6.88),(TOWER_WIDTH,TOWER_DEPTH,.24),"roof",.035)
    for sign in (-1,1):
        box(parts,mats,(0,sign*1.83,TOWER_DECK+.46),(3.76,.17,.92),"wood",.018)
        box(parts,mats,(sign*1.83,0,TOWER_DECK+.46),(.17,3.49,.92),"wood",.018)
        box(parts,mats,(0,sign*1.86,TOWER_DECK+.94),(3.88,.15,.075),"wood_light")
        box(parts,mats,(sign*1.86,0,TOWER_DECK+.94),(.15,3.77,.075),"wood_light")
        for step in range(7):
            x=(step-3)*.51
            box(parts,mats,(x,sign*1.918,TOWER_DECK+.49),(.043,.021,.81),"wood_light")
            box(parts,mats,(sign*1.918,x,TOWER_DECK+.49),(.021,.043,.81),"wood_light")
        for step in range(8):
            x=(step-3.5)*.49
            box(parts,mats,(x,0,6.997),(.043,3.89,.006),"edge")
    # Diagonal timbers stay entirely inside the footprint.
    for sign in (-1,1):
        brace=box(parts,mats,(0,sign*1.78,2.22),(4.30,.13,.13),"wood",.012)
        brace.rotation_euler.y=sign*.62
        brace=box(parts,mats,(sign*1.78,0,2.22),(.13,4.30,.13),"wood",.012)
        brace.rotation_euler.x=-sign*.62
    finish(parts, "forest_watchtower", (TOWER_WIDTH,TOWER_DEPTH,TOWER_HEIGHT), 1800)

if __name__=="__main__":
    palette=materials()
    sandbags(palette)
    tower(palette)
