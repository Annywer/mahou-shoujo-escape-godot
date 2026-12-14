"""Render facility access items and equipment with the factory icon lighting."""
import math
import sys
from pathlib import Path

import bpy
from mathutils import Vector

output = Path(__file__).resolve().parents[1] / "items"


def material(name, color):
    mat = bpy.data.materials.new(name)
    mat.use_nodes = True
    shader = mat.node_tree.nodes.get("Principled BSDF")
    shader.inputs["Base Color"].default_value = (*color, 1)
    shader.inputs["Metallic"].default_value = 0.65
    shader.inputs["Roughness"].default_value = 0.32
    return mat


def rod(path, radius, mat):
    curve = bpy.data.curves.new("Rounded section", "CURVE")
    curve.dimensions = "3D"
    curve.resolution_u = 16
    curve.bevel_depth = radius
    curve.bevel_resolution = 4
    curve.use_fill_caps = True
    spline = curve.splines.new("BEZIER")
    spline.bezier_points.add(len(path) - 1)
    for point, xy in zip(spline.bezier_points, path):
        point.co = (*xy, 0)
        point.handle_left_type = point.handle_right_type = "AUTO"
    obj = bpy.data.objects.new("Blank", curve)
    bpy.context.collection.objects.link(obj)
    curve.materials.append(mat)


def key():
    brass = material("Warm brass", (0.76, 0.45, 0.13))
    bpy.ops.mesh.primitive_torus_add(location=(-0.56, 0, 0), major_radius=0.28, minor_radius=0.072)
    bpy.context.object.data.materials.append(brass)
    rod([(-0.34, 0), (0.77, 0)], 0.083, brass)
    for x, length in ((0.46, 0.2), (0.67, 0.29)):
        bpy.ops.mesh.primitive_cube_add(size=1, location=(x, -length / 2, 0))
        tooth = bpy.context.object
        tooth.dimensions = (0.13, length, 0.115)
        bpy.ops.object.transform_apply(location=False, rotation=False, scale=True)
        bevel = tooth.modifiers.new("Rounded corners", "BEVEL")
        bevel.width, bevel.segments = 0.022, 3
        tooth.data.materials.append(brass)


def wire():
    steel = material("Cool steel", (0.45, 0.56, 0.63))
    rod([(-0.82, 0.16), (-0.68, 0.19), (-0.31, 0.04), (0.56, -0.06),
         (0.75, -0.02), (0.81, 0.13)], 0.041, steel)


def cell_key():
    steel = material("Brushed steel", (0.58, 0.67, 0.72))
    blue = material("Blue steel bow", (0.12, 0.32, 0.48))
    bpy.ops.mesh.primitive_torus_add(major_segments=4, location=(-0.50, 0, 0),
                                     major_radius=0.32, minor_radius=0.085)
    bpy.context.object.data.materials.append(blue)
    rod([(-0.29, 0), (0.75, 0)], 0.079, steel)
    for x, length in ((0.35, 0.21), (0.52, 0.30), (0.69, 0.17)):
        bpy.ops.mesh.primitive_cube_add(size=1, location=(x, -length / 2, 0))
        tooth = bpy.context.object
        tooth.dimensions = (0.14, length, 0.12)
        bpy.ops.object.transform_apply(location=False, rotation=False, scale=True)
        bevel = tooth.modifiers.new("Cut edges", "BEVEL")
        bevel.width, bevel.segments = 0.02, 2
        tooth.data.materials.append(steel)


def plate(name, center, size, bevel, mat):
    bpy.ops.mesh.primitive_cube_add(size=1, location=center)
    part = bpy.context.object
    part.name = name
    part.dimensions = size
    bpy.ops.object.transform_apply(location=False, rotation=False, scale=True)
    edge = part.modifiers.new("Milled edge", "BEVEL")
    edge.width, edge.segments = bevel, 5
    part.modifiers.new("Face normals", "WEIGHTED_NORMAL")
    part.data.materials.append(mat)


def access_card():
    pearl = material("Pearl laminate", (0.71, 0.79, 0.82))
    ink = material("Ink blue", (0.018, 0.068, 0.13))
    sea = material("Turquoise print", (0.05, 0.51, 0.53))
    gold = material("Chip contacts", (0.83, 0.52, 0.17))
    plate("Pass", (0, 0, 0), (1.43, 0.91, 0.055), 0.027, pearl)
    plate("Security stripe", (0.33, 0, 0.031), (0.38, 0.9, 0.01), 0.004, ink)
    plate("Edge stripe", (0.57, 0, 0.031), (0.06, 0.9, 0.01), 0.004, sea)
    for x in (-0.43, -0.33, -0.23):
        for y in (0.04, 0.15):
            plate("Contact", (x, y, 0.036), (0.088, 0.10, 0.018), 0.008, gold)
    for i, width in enumerate((0.40, 0.24)):
        plate("ID bars", (-0.44 + width / 2, -0.14 - i * 0.08, 0.036),
              (width, 0.027, 0.011), 0.005, ink)


def card_reader():
    frame = material("Graphite housing", (0.095, 0.14, 0.17))
    glass = material("Blue ceramic", (0.025, 0.075, 0.105))
    silver = material("Printed silver", (0.54, 0.73, 0.75))
    plate("Housing", (0, 0, 0), (0.95, 1.33, 0.16), 0.075, frame)
    plate("Contact face", (0, 0, 0.082), (0.81, 1.17, 0.047), 0.022, glass)
    for radius in (0.13, 0.23, 0.33):
        points = []
        for angle in range(-48, 49, 12):
            angle = math.radians(angle)
            points.append((radius * math.cos(angle) - 0.17, radius * math.sin(angle)))
        rod(points, 0.015, silver)
    for obj in bpy.context.collection.objects:
        if obj.type == "CURVE":
            obj.location.z = 0.117
    plate("Indicator bezel", (0, 0.44, 0.11), (0.56, 0.053, 0.019), 0.009, silver)


requested = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
for name, build in (("restraint_key", key), ("slender_wire", wire), ("cell_door_key", cell_key),
                    ("exit_keycard", access_card), ("card_reader", card_reader)):
    if requested and name not in requested:
        continue
    bpy.ops.wm.read_factory_settings(use_empty=True)
    scene = bpy.context.scene
    build()
    bpy.ops.object.camera_add(location=(0, -1.5, 4))
    camera = bpy.context.object
    camera.rotation_euler = (-camera.location).to_track_quat("-Z", "Y").to_euler()
    if name != "card_reader":
        camera.rotation_euler.rotate_axis("Z", math.radians(-30))
    camera.data.type, camera.data.ortho_scale = "ORTHO", 1.84
    scene.camera = camera
    for position, energy, size in [((-1.5, 2, 3), 300, 3), ((1, -1.5, 2), 220, 2)]:
        bpy.ops.object.light_add(type="AREA", location=position)
        lamp = bpy.context.object
        lamp.rotation_euler = (-Vector(position)).to_track_quat("-Z", "Y").to_euler()
        lamp.data.energy, lamp.data.size = energy, size
    scene.render.engine = "CYCLES"
    scene.cycles.samples = 24
    scene.render.film_transparent = True
    scene.render.resolution_x = scene.render.resolution_y = 180
    scene.render.resolution_percentage = 100
    scene.render.image_settings.color_mode = "RGBA"
    folder = output.parent / "factory" / "art" if name == "card_reader" else output
    scene.render.filepath = str(folder / (name + ".png"))
    bpy.ops.render.render(write_still=True)
