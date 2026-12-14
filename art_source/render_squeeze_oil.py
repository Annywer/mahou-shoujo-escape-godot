"""Render the squeeze oiler inventory sprite with Blender 4.2."""
import math
import sys
from pathlib import Path

import bpy
from mathutils import Vector

output = Path(sys.argv[sys.argv.index("--") + 1]).resolve()
bpy.ops.wm.read_factory_settings(use_empty=True)
scene = bpy.context.scene

def material(name, color, roughness):
    mat = bpy.data.materials.new(name)
    mat.use_nodes = True
    shader = mat.node_tree.nodes.get("Principled BSDF")
    shader.inputs["Base Color"].default_value = (*color, 1)
    shader.inputs["Roughness"].default_value = roughness
    return mat

def shell(name, rings, mat, fluting=0):
    verts, faces = [], []
    n = 64
    for z, width, depth in rings:
        for i in range(n):
            a = i * math.tau / n
            k = 1 - fluting * (i % 2)
            verts.append((math.cos(a)*width*k, math.sin(a)*depth*k, z))
    for r in range(len(rings)-1):
        for i in range(n):
            j = (i+1) % n
            faces.append((r*n+i, r*n+j, (r+1)*n+j, (r+1)*n+i))
    faces.extend([tuple(reversed(range(n))), tuple(range(len(verts)-n, len(verts)))])
    mesh = bpy.data.meshes.new(name)
    mesh.from_pydata(verts, [], faces)
    obj = bpy.data.objects.new(name, mesh)
    scene.collection.objects.link(obj)
    mesh.materials.append(mat)
    for face in mesh.polygons[:-2]:
        face.use_smooth = not fluting
    return obj

plastic = material("Amber squeeze bottle", (.64, .285, .045), .36)
label = material("Blue-green label", (.022, .155, .17), .55)
cream = material("Cream print", (.92, .81, .55), .54)
cap = material("Graphite cap", (.035, .049, .056), .4)
spout = material("Ivory applicator", (.90, .79, .57), .36)
shell("Bottle", [(.03,.23,.135),(.065,.30,.165),(.13,.32,.18),(.68,.32,.18),
                (.77,.30,.17),(.84,.23,.15),(.88,.126,.10)], plastic)
shell("Wrap label", [(.235,.324,.184),(.61,.324,.184)], label)
shell("Label rim", [(.245,.326,.186),(.257,.326,.186)], cream)
shell("Ribbed collar", [(.86,.122,.12),(.88,.137,.134),(.99,.137,.134),(1.01,.105,.10)], cap, .1)
shell("Applicator nozzle", [(1.0,.09,.085),(1.05,.083,.08),(1.29,.035,.032),(1.33,.024,.023)], spout)
shell("Spout opening", [(1.329,.014,.014),(1.334,.014,.014)], cap)
outline = [(0,.54),(.051,.457),(.064,.422),(.056,.394),(.034,.372),
           (0,.366),(-.034,.372),(-.056,.394),(-.064,.422),(-.051,.457)]
mesh = bpy.data.meshes.new("Oil drop print")
mesh.from_pydata([(x,-.187,z) for x,z in outline], [], [tuple(range(len(outline)))])
scene.collection.objects.link(bpy.data.objects.new("Oil drop print",mesh))
mesh.materials.append(cream)
target = Vector((0,0,.66))
bpy.ops.object.camera_add(location=(1.25,-4.2,2.0))
camera = bpy.context.object
camera.rotation_euler = (target-camera.location).to_track_quat("-Z","Y").to_euler()
camera.rotation_euler.rotate_axis("Z", math.radians(-21))
camera.data.type, camera.data.ortho_scale = "ORTHO",1.48
scene.camera = camera
for position, watts, size in [((-2,-3,3),280,2.4),((2,-1,2),120,2.1),((0,2,3),190,2)]:
    bpy.ops.object.light_add(type="AREA",location=position)
    lamp = bpy.context.object
    lamp.rotation_euler = (target-lamp.location).to_track_quat("-Z","Y").to_euler()
    lamp.data.energy, lamp.data.size = watts,size
scene.render.engine = "CYCLES"
scene.cycles.samples = 24
scene.render.film_transparent = True
scene.render.resolution_x = scene.render.resolution_y = 180
scene.render.resolution_percentage = 100
scene.render.image_settings.color_mode = "RGBA"
scene.render.filepath = str(output)
bpy.ops.render.render(write_still=True)
