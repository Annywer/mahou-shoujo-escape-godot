"""Render the loose hacksaw blade inventory and floor sprite in Blender 4.2."""
import math
import sys
from pathlib import Path

import bpy

output = Path(sys.argv[sys.argv.index("--") + 1]).resolve()
bpy.ops.wm.read_factory_settings(use_empty=True)
scene = bpy.context.scene
outline = [(-1, -.08), (-.95, -.13)]
for tooth in range(25):
    x = -.94 + tooth * .075
    outline.extend([(x, -.12), (x + .015, -.16), (x + .06, -.12)])
outline.extend([(.96, -.12), (1, -.06), (1, .08), (.95, .13), (-.95, .13), (-1, .075)])
n = len(outline)
verts = [(x, y, z) for z in (0, .018) for x, y in outline]
faces = [tuple(reversed(range(n))), tuple(range(n, 2*n))]
faces.extend((i, (i+1) % n, n + (i+1) % n, n+i) for i in range(n))
mesh = bpy.data.meshes.new("Toothed blank")
mesh.from_pydata(verts, [], faces)
mesh.update()
blade = bpy.data.objects.new("Loose saw blade", mesh)
scene.collection.objects.link(blade)
for x in (-.87, .87):
    bpy.ops.mesh.primitive_cylinder_add(vertices=32, radius=.055, depth=.1, location=(x, .015, .01))
    bore = bpy.context.object
    cut = blade.modifiers.new("Mounting hole", "BOOLEAN")
    cut.object = bore
    bpy.context.view_layer.objects.active = blade
    bpy.ops.object.modifier_apply(modifier=cut.name)
    bpy.data.objects.remove(bore, do_unlink=True)
bevel = blade.modifiers.new("Worn edges", "BEVEL")
bevel.width = .003
bevel.segments = 2
material = bpy.data.materials.new("Pitted steel and oxide")
material.use_nodes = True
nodes = material.node_tree.nodes
links = material.node_tree.links
shader = nodes.get("Principled BSDF")
noise = nodes.new("ShaderNodeTexNoise")
noise.inputs["Scale"].default_value = 5.5
noise.inputs["Detail"].default_value = 4
coords = nodes.new("ShaderNodeTexCoord")
links.new(coords.outputs["Object"], noise.inputs["Vector"])
ramp = nodes.new("ShaderNodeValToRGB")
stops = [(0.23, (.085, .037, .025)), (.44, (.32, .115, .041)),
         (.50, (.19, .082, .039)), (.55, (.19, .22, .22)), (.73, (.53, .60, .59))]
ramp.color_ramp.elements.remove(ramp.color_ramp.elements[1])
for i, (position, color) in enumerate(stops):
    stop = ramp.color_ramp.elements.new(position) if i else ramp.color_ramp.elements[0]
    stop.position = position
    stop.color = (*color, 1)
links.new(noise.outputs["Fac"], ramp.inputs["Fac"])
links.new(ramp.outputs["Color"], shader.inputs["Base Color"])
shader.inputs["Metallic"].default_value = .40
shader.inputs["Roughness"].default_value = .71
mesh.materials.append(material)
blade.rotation_euler.z = math.radians(29)
bpy.ops.object.camera_add(location=(0, 0, 4), rotation=(0, 0, 0))
scene.camera = bpy.context.object
scene.camera.data.type = "ORTHO"
scene.camera.data.ortho_scale = 1.97
for x, y, energy, size in [(-1, 1.4, 115, 2.4), (1, -1, 65, 2)]:
    bpy.ops.object.light_add(type="AREA", location=(x, y, 2))
    lamp = bpy.context.object
    lamp.rotation_euler = (-lamp.location).to_track_quat("-Z", "Y").to_euler()
    lamp.data.energy, lamp.data.size = energy, size
scene.render.engine = "CYCLES"
scene.cycles.samples = 24
scene.render.film_transparent = True
scene.render.resolution_x = scene.render.resolution_y = 180
scene.render.resolution_percentage = 100
scene.render.image_settings.color_mode = "RGBA"
scene.render.filepath = str(output)
bpy.ops.render.render(write_still=True)
