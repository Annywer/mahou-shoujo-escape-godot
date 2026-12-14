"""Generate the pair of patent-leather pumps for the rotating equipment viewer."""
import json
import math
import struct
from pathlib import Path

import numpy as np

output = Path(__file__).resolve().parents[1] / "items/models/high_heels.glb"
data = bytearray()
views, accessors, primitives = [], [], []
materials = []
for name, color, gloss in [
    ("Cherry patent", [0.34, 0.022, 0.043], 0.24),
    ("Charcoal outsole", [0.028, 0.020, 0.023], 0.47),
    ("Leather lining", [0.155, 0.059, 0.06], 0.62),
    ("Piping", [.126,.008,.022], .38),
    ("Trim", [.82,.58,.23], .23),
]:
    materials.append({"name": name, "doubleSided": True, "pbrMetallicRoughness": {
        "baseColorFactor": color + [1], "metallicFactor": 0.81 if name=="Trim" else 0.08, "roughnessFactor": gloss}})


def accessor(values, dtype, form, component):
    while len(data) % 4:
        data.append(0)
    values = np.asarray(values, dtype=dtype)
    view = len(views)
    views.append({"buffer": 0, "byteOffset": len(data), "byteLength": values.nbytes})
    data.extend(values.tobytes())
    accessors.append({"bufferView": view, "componentType": component, "count": len(values),
                      "type": form, "min": np.atleast_1d(values.min(axis=0)).tolist(),
                      "max": np.atleast_1d(values.max(axis=0)).tolist()})
    return len(accessors) - 1


def surface(fn, rows, cols, material):
    vertices = np.array([fn(i / rows, j / cols) for i in range(rows + 1) for j in range(cols + 1)])
    triangles = []
    for i in range(rows):
        for j in range(cols):
            a = i * (cols + 1) + j
            triangles.extend([(a, a + cols + 1, a + 1), (a + 1, a + cols + 1, a + cols + 2)])
    triangles = np.array(triangles)
    normals = np.zeros_like(vertices)
    for a, b, c in triangles:
        n = np.cross(vertices[b] - vertices[a], vertices[c] - vertices[a])
        normals[[a, b, c]] += n
    norms = np.linalg.norm(normals, axis=1, keepdims=True)
    normals /= np.maximum(norms, 1e-10)
    primitives.append({"attributes": {"POSITION": accessor(vertices, "<f4", "VEC3", 5126),
                                       "NORMAL": accessor(normals, "<f4", "VEC3", 5126)},
                       "indices": accessor(triangles.flatten(), "<u2", "SCALAR", 5123), "material": material})


def width(t):
    return np.interp(t, [0, .05, .16, .32, .49, .68, .76, .88, 1],
                     [.015, .17, .205, .17, .16, .24, .245, .155, .008])


def footbed(t):
    s = np.clip((t - .12) / .59, 0, 1)
    return .26 - .65 * s * s * (3 - 2 * s) + .06 * max(0, (t - .84) / .16) ** 2


def bed(t, v):
    return [(2 * v - 1) * width(t), footbed(t), 1.65 * t - .825]


surface(bed, 60, 4, 2)
surface(lambda t, v: [bed(t,v)[0], footbed(t) - .045, bed(t,v)[2]], 60, 4, 1)
for side in (-1, 1):
    surface(lambda t, v: [side * width(t), footbed(t) - v * .045, 1.65*t-.825], 60, 1, 1)


def vamp(u, v):
    t = .69 + .31*u + .07*(1-u)*math.sin(math.pi*v)
    return [(2*v-1)*width(t), footbed(t)+.17*(1-u)**.65*math.sin(math.pi*v)**.63, 1.65*t-.825]


surface(vamp, 25, 32, 0)
for side in (-1, 1):
    def counter(u, v):
        t = .002+.34*u
        return [side*width(t)*(1-.13*v), footbed(t)+.24*(1-u*u)*v, 1.65*t-.825]
    surface(counter, 30, 6, 0)

    def strap(u, v):
        t = .25 + .46*u + .045*(v-.5)
        return [side*(2*u-1)*width(t), footbed(t) + .17*(1-u) + .23*math.sin(math.pi*u),
                1.65*t-.825]
    surface(strap, 48, 6, 0)
    for edge in [0, .94]:
        surface(lambda t,u: np.array(strap(t,edge+.06*u))+[0,.003,0],48,1,3)
    surface(lambda t,u: [side*width(t)*1.006, footbed(t)-.009-.012*u, 1.65*t-.825],64,1,4)
    surface(lambda t,u: [side*width(t)*.915, footbed(t)+.004, 1.65*t-.825+.002*u],64,1,3)
    surface(lambda t,u: np.array(counter(t,.91+.09*u))+[side*.002,0,0],32,2,3)
surface(lambda t,u: np.array(vamp(.045*t,u))+[0,.003,0],3,32,3)
surface(lambda t,u: [.115*(u-.5),footbed(.1+.12*t)+.004,1.65*(.1+.12*t)-.825],8,2,3)
for i in range(3):
    surface(lambda t,u:[.071*(u-.5),.269, -.60+i*.018+.008*t],1,1,4)


def stiletto(v, u):
    angle = 2*math.pi*u
    r = .035 + .10*v**3
    return [r*math.cos(angle), -.43+.65*v, -.60-.07*(1-v)+r*math.sin(angle)]


surface(stiletto, 18, 28, 0)
surface(lambda v,u: [.039*math.cos(2*math.pi*u), -.445+.025*v, -.67+.039*math.sin(2*math.pi*u)], 2, 28, 1)
surface(lambda v,u: [.038*math.cos(2*math.pi*u), -.416+.042*v, -.67+.006*v+.038*math.sin(2*math.pi*u)], 3, 28, 4)
nodes = []
for side in (-1, 1):
    angle = -.6 + .08*side
    nodes.append({"mesh": 0, "translation": [.35*side, 0, .12*side],
                  "rotation": [0, math.sin(angle/2), 0, math.cos(angle/2)]})
while len(data) % 4:
    data.append(0)
doc = {"asset":{"version":"2.0"}, "scene":0, "scenes":[{"nodes":[0,1]}], "nodes":nodes,
       "meshes":[{"primitives":primitives}], "materials":materials, "accessors":accessors,
       "bufferViews":views, "buffers":[{"byteLength":len(data)}]}
meta = json.dumps(doc, separators=(",", ":")).encode()
meta += b" " * (-len(meta) % 4)
output.write_bytes(struct.pack("<4sII", b"glTF", 2, 28+len(meta)+len(data)) +
                   struct.pack("<I4s",len(meta),b"JSON") + meta +
                   struct.pack("<I4s",len(data),b"BIN\0") + data)
