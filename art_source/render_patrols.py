"""Render four top-down animation frames for each factory patrol."""
from math import cos, pi, sin
from pathlib import Path

import bpy


OUT = Path(__file__).resolve().parents[1] / "factory" / "art"
PITCH = 3.4


def finish(name, color, metal=0.35, glow=0):
    mat = bpy.data.materials.new(name)
    mat.diffuse_color = (*color, 1)
    mat.use_nodes = True
    surface = mat.node_tree.nodes.get("Principled BSDF")
    surface.inputs["Base Color"].default_value = (*color, 1)
    surface.inputs["Metallic"].default_value = metal
    surface.inputs["Roughness"].default_value = 0.34
    if glow:
        surface.inputs["Emission Color"].default_value = (*color, 1)
        surface.inputs["Emission Strength"].default_value = glow
    return mat


def block(name, xyz, size, mat, bevel=0.03, yaw=0):
    x, y, z = xyz
    bpy.ops.mesh.primitive_cube_add(size=1, location=(x + origin, y, z))
    obj = bpy.context.object
    obj.name = name
    obj.dimensions = size
    bpy.ops.object.transform_apply(location=False, rotation=False, scale=True)
    obj.rotation_euler.z = yaw
    edge = obj.modifiers.new("Edge highlights", "BEVEL")
    edge.width, edge.segments = bevel, 3
    obj.modifiers.new("Normals", "WEIGHTED_NORMAL")
    obj.data.materials.append(mat)
    return obj


def disk(x, y, z, radius, depth, mat, axle=False):
    bpy.ops.mesh.primitive_cylinder_add(vertices=32, radius=radius, depth=depth,
                                        location=(x + origin, y, z),
                                        rotation=(pi / 2 if axle else 0, 0, 0))
    obj = bpy.context.object
    edge = obj.modifiers.new("Rim", "BEVEL")
    edge.width, edge.segments = 0.022, 2
    obj.modifiers.new("Normals", "WEIGHTED_NORMAL")
    obj.data.materials.append(mat)


def drone(frame):
    for dx in (-1, 1):
        for dy in (-1, 1):
            x, y = dx * .88, dy * .87
            block("Outrigger", (x/2, y/2, .22), (1.27, .19, .15), graphite,
                  yaw=dx*dy*pi/4)
            bpy.ops.mesh.primitive_torus_add(location=(origin+x, y, .34),
                                             major_radius=.51, minor_radius=.065)
            bpy.context.object.data.materials.append(shell)
            for n in range(3):
                angle = n*2*pi/3 + dx*dy*frame*pi/6
                block("Rotor blade", (x+.26*cos(angle), y+.26*sin(angle), .38),
                      (.44,.14,.06), blade, .04, angle)
            disk(x, y, .41, .105, .1, graphite)
    block("Fuselage", (0,0,.38), (1.67,.91,.34), graphite, .15)
    block("Top fairing", (-.09,0,.59), (1.37,.78,.23), shell, .11)
    block("Spine", (-.35,0,.72), (.67,.27,.06), blue)
    for y in (-.27,.27):
        block("Navigation light", (-.1,y,.715), (.41,.055,.035), ice)
    block("Sensor nose", (.76,0,.56), (.30,.63,.25), blue, .10)
    block("Optic", (.86,0,.69), (.09,.43,.045), ice)


def rover(frame):
    for x in (-.72, .74):
        for side in (-1, 1):
            y = side * .91
            disk(x, y, .37, .37, .33, rubber, True)
            for n in range(10):
                angle = (n + frame/4)*pi/5
                tread = block("Tread", (x+.36*sin(angle), y, .37+.36*cos(angle)),
                              (.074,.32,.047), graphite, .012)
                tread.rotation_euler.y = angle
    block("Chassis", (0,0,.49), (2.54,1.65,.58), graphite, .12)
    block("Service cover", (-.07,0,.82), (2.26,1.49,.24), amber, .11)
    block("Rear inset", (-.49,0,.952), (.70,1.12,.05), blue, .05)
    for y in (-.41,-.21,0,.21,.41):
        block("Vent slat", (-.49,y,.996), (.50,.062,.05), blade)
    block("Front sensor", (1.10,0,.77), (.30,1.38,.33), blue, .07)
    block("Optical strip", (1.19,0,.946), (.083,.85,.04), orange)
    for y in (-.53,.53):
        block("Corner marking", (.55,y,.954), (.45,.09,.04), shell, .017)
    for y in (-.38,.38):
        disk(.32,y,.96,.05,.038,graphite)


for name, build in (("patrol_drone", drone), ("patrol_box", rover)):
    bpy.ops.wm.read_factory_settings(use_empty=True)
    graphite = finish("Graphite", (.045,.065,.09))
    shell = finish("Ivory ceramic", (.78,.84,.83))
    blue = finish("Petrol blue", (.055,.17,.21))
    blade = finish("Brushed alloy", (.31,.47,.52))
    ice = finish("Sensor cyan", (.03,.78,.94), glow=.8)
    rubber = finish("Rubber", (.018,.024,.029), 0)
    amber = finish("Ochre enamel", (.82,.39,.089))
    orange = finish("Sensor amber", (1,.44,.06), glow=.9)
    for frame in range(4):
        origin = (frame-1.5)*PITCH
        build(frame)
    scene = bpy.context.scene
    bpy.ops.object.camera_add(location=(0,0,9), rotation=(0,0,0))
    scene.camera = bpy.context.object
    scene.camera.data.type = "ORTHO"
    scene.camera.data.ortho_scale = 4*PITCH
    for angle, power in [((.44,-.58,-.3),3), ((-.42,.28,1.2),1.2)]:
        bpy.ops.object.light_add(type="SUN", rotation=angle)
        bpy.context.object.data.energy = power
        bpy.context.object.data.angle = .3
    scene.render.engine = "CYCLES"
    scene.cycles.samples = 16
    scene.render.film_transparent = True
    scene.render.resolution_x, scene.render.resolution_y = 768,192
    scene.render.resolution_percentage = 100
    scene.render.image_settings.color_mode = "RGBA"
    scene.render.filepath = str(OUT / (name + ".png"))
    bpy.ops.render.render(write_still=True)
