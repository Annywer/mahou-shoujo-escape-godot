"""Blender 4.2: blender -b -P render_storage_knob.py -- <factory/art directory>."""
import bpy
import math
import sys
from pathlib import Path
from mathutils import Vector

out = Path(sys.argv[sys.argv.index("--") + 1])
bpy.ops.wm.read_factory_settings(use_empty=True)
scene = bpy.context.scene
scene.render.engine = "CYCLES"
scene.cycles.samples = 32
scene.cycles.use_denoising = True
scene.world = bpy.data.worlds.new("Workshop")
scene.world.color = (.35, .35, .35)
scene.render.film_transparent = True
scene.render.image_settings.color_mode = "RGBA"
scene.render.resolution_percentage = 100

def metal(name, color, roughness):
    mat = bpy.data.materials.new(name)
    mat.use_nodes = True
    shader = mat.node_tree.nodes.get("Principled BSDF")
    shader.inputs["Base Color"].default_value = (*color, 1)
    shader.inputs["Metallic"].default_value = .83
    shader.inputs["Roughness"].default_value = roughness
    return mat

brass = metal("Brushed brass", (.66,.39,.12), .28)
dark = metal("Antique brass", (.26,.14,.055), .36)
def collar(y, radius, length, material):
    bpy.ops.mesh.primitive_cylinder_add(vertices=80, radius=radius, depth=length,
        location=(0,y,0), rotation=(math.pi/2,0,0))
    part = bpy.context.object
    part.data.materials.append(material)
    bevel = part.modifiers.new("Rounded lip", "BEVEL")
    bevel.width = min(length*.22, .035)
    bevel.segments = 3
    part.modifiers.new("Face normals", "WEIGHTED_NORMAL")

collar(.24,.48,.09,dark)
collar(.18,.455,.12,brass)
collar(.10,.32,.10,dark)
collar(-.06,.20,.31,brass)
bpy.ops.mesh.primitive_uv_sphere_add(segments=64,ring_count=40,location=(0,-.40,0))
knob=bpy.context.object
knob.scale=(.42,.35,.42)
knob.data.materials.append(brass)
for poly in knob.data.polygons:
    poly.use_smooth=True
collar(-.732,.11,.029,dark)
collar(-.75,.085,.015,brass)
for x,y,z,size,power in [(-2,-2,3,2.2,320),(2,-1,1,.85,85),(0,2,1,1.5,120)]:
    bpy.ops.object.light_add(type="AREA",location=(x,y,z))
    lamp=bpy.context.object
    lamp.rotation_euler=(-lamp.location).to_track_quat("-Z","Y").to_euler()
    lamp.data.energy=power
    lamp.data.size=size

bpy.ops.object.camera_add()
cam=bpy.context.object
scene.camera=cam
cam.data.type="ORTHO"
for name, direction, frame, width, height in [
    ("round_knob",(0,-.2,1),1.22,128,128),
    ("round_knob_detail",(.95,-1.4,.7),2.5,480,240)
]:
    focus=Vector((0,-.20,0))
    cam.location=focus+Vector(direction).normalized()*5
    cam.rotation_euler=(focus-cam.location).to_track_quat("-Z","Y").to_euler()
    cam.data.ortho_scale=frame
    scene.render.resolution_x,scene.render.resolution_y=width,height
    scene.render.filepath=str(out/(name+".png"))
    bpy.ops.render.render(write_still=True)
