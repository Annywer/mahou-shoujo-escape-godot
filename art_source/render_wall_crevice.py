"""Render the concrete fracture for the facility inspection panel in Blender 4.2."""
import math
import sys
from pathlib import Path

import bpy

out = Path(sys.argv[sys.argv.index("--") + 1]).resolve()
bpy.ops.wm.read_factory_settings(use_empty=True)
scene = bpy.context.scene
scene.render.engine = "CYCLES"
scene.cycles.samples = 24
scene.cycles.use_denoising = True
scene.render.film_transparent = True
scene.render.image_settings.color_mode = "RGBA"
scene.render.resolution_percentage = 100
scene.world = bpy.data.worlds.new("Interior")
scene.world.color = (.28, .30, .34)

def stone(name, tone, grain):
    mat = bpy.data.materials.new(name)
    mat.use_nodes = True
    nodes = mat.node_tree.nodes
    links = mat.node_tree.links
    shader = nodes.get("Principled BSDF")
    shader.inputs["Roughness"].default_value = .94
    noise = nodes.new("ShaderNodeTexNoise")
    noise.inputs["Scale"].default_value = 67
    noise.inputs["Detail"].default_value = 3
    ramp = nodes.new("ShaderNodeValToRGB")
    for stop, factor in zip(ramp.color_ramp.elements, (1-grain, 1+grain)):
        stop.color = (*[v*factor for v in tone], 1)
    links.new(noise.outputs["Fac"], ramp.inputs["Fac"])
    links.new(ramp.outputs["Color"], shader.inputs["Base Color"])
    bump = nodes.new("ShaderNodeBump")
    bump.inputs["Strength"].default_value = .27
    bump.inputs["Distance"].default_value = .032
    links.new(noise.outputs["Fac"], bump.inputs["Height"])
    links.new(bump.outputs["Normal"], shader.inputs["Normal"])
    return mat

face = stone("Cast face", (.38,.40,.39), .26)
lip = stone("Exposed aggregate", (.44,.42,.36), .55)
edge = stone("Fractured concrete", (.23,.25,.24), .52)
throat = stone("Inner edge", (.085,.095,.10), .4)
deep = stone("Recess", (.022,.029,.033), .3)

def mesh(name, verts, faces, mats, indices):
    data = bpy.data.meshes.new(name)
    data.from_pydata(verts, [], faces)
    obj = bpy.data.objects.new(name, data)
    scene.collection.objects.link(obj)
    for mat in mats:
        data.materials.append(mat)
    for poly, index in zip(data.polygons, indices):
        poly.material_index = index
    return obj

# Two chipped banks follow the same fracture. The re-entrant faces cast shadows into the opening.
xs = [-1.45,-1.14,-.97,-.69,-.50,-.21,.06,.21,.40,.62,.83,1.03,1.34]
ys = [.13,.07,.12,-.02,.025,-.13,-.075,-.105,.00,-.055,.05,.025,.20]
width = [.004,.016,.009,.034,.055,.078,.135,.112,.091,.056,.032,.012,.003]
banks = []
for sign in [-1, 1]:
    rows = []
    for i,(x,y,w) in enumerate(zip(xs,ys,width)):
        chip = w*(.4+.85*abs(math.sin(i*3.3+sign)))
        rows.append([(x,y+sign*(w+chip),0), (x,y+sign*w,-.024),
                     (x,y+sign*w*.69,-.14), (x,y+sign*w*.48,-.22)])
    banks.append(rows)
verts, faces, material_ids = [], [], []
def quad(points, index):
    start = len(verts)
    verts.extend(points)
    faces.append(tuple(range(start,start+4)))
    material_ids.append(index)
for i in range(len(xs)-1):
    for bank in range(2):
        row, next_row = banks[bank][i:i+2]
        for j in range(3):
            polygon = [row[j], next_row[j], next_row[j+1], row[j+1]]
            quad(polygon if bank==0 else polygon[::-1], (int(i%3==0),1,2)[j])
    quad([banks[0][i][3],banks[0][i+1][3],banks[1][i+1][3],banks[1][i][3]],3)
mesh("Broken edges and recess", verts, faces, [lip,edge,throat,deep], material_ids)
verts, faces, material_ids = [], [], []
for i in range(len(xs)-1):
    for bank, outer in [(0,-2),(1,2)]:
        p, q = banks[bank][i][0], banks[bank][i+1][0]
        polygon = [(xs[i],outer,0),(xs[i+1],outer,0),q,p]
        quad(polygon if bank==0 else polygon[::-1],0)
for left,right in [(-3,xs[0]),(xs[-1],3)]:
    quad([(left,-2,0),(right,-2,0),(right,2,0),(left,2,0)],0)
mesh("Wall face", verts, faces, [face], material_ids)
for xyz, power, size in [((-2,-2,4),260,2.4),((1,3,2),85,3)]:
    bpy.ops.object.light_add(type="AREA", location=xyz)
    lamp = bpy.context.object
    lamp.rotation_euler = (-lamp.location).to_track_quat("-Z","Y").to_euler()
    lamp.data.energy, lamp.data.size = power,size
bpy.ops.object.camera_add()
cam = bpy.context.object
cam.data.type = "ORTHO"
scene.camera = cam
cam.location = (.30,-1.1,4.2)
cam.rotation_euler = (-cam.location).to_track_quat("-Z","Y").to_euler()
cam.data.ortho_scale = 3.4
scene.render.resolution_x, scene.render.resolution_y = 480,240
scene.render.filepath = str(out / "wall_crevice_detail.png")
bpy.ops.render.render(write_still=True)
