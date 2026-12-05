"""Prévia das lojas dos mercadores a partir de build/lojas/lojas.json (ver lojas.luau)."""

import json
import math
import os

import bpy
from mathutils import Matrix, Vector

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", ".."))
OUT = os.path.join(ROOT, "build", "lojas")
TITLES = {
    "Sucateiro": "Ferro-velho do Zé Sucata",
    "Cometa": "Empório da Dona Cometa",
    "Colecionador": "Gabinete do Colecionador",
    "Cosmico": "Nave do Mercador Cósmico",
}
KEEPERS = {
    "Sucateiro": ("#E0AC82", "#D67028", "#FFCD28"),
    "Cometa": ("#BE8664", "#148CAA", "#FF78BE"),
    "Colecionador": ("#D4DCD6", "#222E28", "#39E58C"),
    "Cosmico": ("#96FFBE", "#5C2A96", "#FFD21F"),
}


def linear(value):
    return value / 12.92 if value <= 0.04045 else ((value + 0.055) / 1.055) ** 2.4


def rgb(code):
    return tuple(linear(int(code[i : i + 2], 16) / 255) for i in (1, 3, 5))


materials = {}


def material(color, kind, alpha):
    key = (color, kind, alpha)
    if key in materials:
        return materials[key]
    made = bpy.data.materials.new("m")
    made.use_nodes = True
    shader = made.node_tree.nodes["Principled BSDF"]
    base = (*rgb(color), 1)
    shader.inputs["Base Color"].default_value = base
    shader.inputs["Roughness"].default_value = 0.35 if kind in ("Metal", "Glass") else 0.7
    shader.inputs["Metallic"].default_value = 0.6 if kind == "Metal" else 0.0
    if kind == "Neon":
        shader.inputs["Emission Color"].default_value = base
        shader.inputs["Emission Strength"].default_value = 1.1
    if alpha > 0:
        shader.inputs["Alpha"].default_value = 1 - alpha
        made.surface_render_method = "BLENDED"
    materials[key] = made
    return made


# Roblox (x, y para cima, frente -z) para Blender (x, y, z para cima).
BASIS = Matrix(((1, 0, 0), (0, 0, -1), (0, 1, 0)))


def add(shape, size, at, turn, mat):
    if shape == "Ball":
        bpy.ops.mesh.primitive_uv_sphere_add(radius=0.5, segments=24, ring_count=14)
    elif shape == "Cylinder":
        bpy.ops.mesh.primitive_cylinder_add(radius=0.5, depth=1, vertices=28)
    else:
        bpy.ops.mesh.primitive_cube_add(size=1)
    obj = bpy.context.object
    mesh = obj.data
    if shape == "Cylinder":
        mesh.transform(Matrix.Rotation(math.pi / 2, 4, "Y"))
        mesh.transform(Matrix.Diagonal((size[0], size[2], size[1], 1)))
    else:
        mesh.transform(Matrix.Diagonal((size[0], size[2], size[1], 1)))
    rx, ry, rz = (math.radians(v) for v in turn)
    rotation = Matrix.Rotation(rx, 3, "X") @ Matrix.Rotation(ry, 3, "Y") @ Matrix.Rotation(rz, 3, "Z")
    world = (BASIS @ rotation @ BASIS.inverted()).to_4x4()
    world.translation = BASIS @ Vector(at)
    obj.matrix_world = world
    mesh.materials.append(mat)
    return obj


def keeper(at, colors):
    skin, suit, hat = colors
    x, y, z = at

    def box(size, offset, color):
        add("Block", size, (x + offset[0], y + offset[1], z + offset[2]), (0, 0, 0), material(color, "Plastic", 0))

    for side in (-0.55, 0.55):
        box((0.9, 2, 0.9), (side, 1, 0), "#33384A")
        box((0.75, 2, 0.8), (side * 2.7, 3, 0), skin)
    box((2.1, 2.1, 1.1), (0, 3.05, 0), suit)
    box((1.3, 1.25, 1.25), (0, 4.75, 0), skin)
    box((1.9, 0.25, 1.8), (0, 5.45, 0), hat)
    box((1.3, 0.8, 1.2), (0, 5.95, 0), hat)
    for side in (-0.3, 0.3):
        box((0.22, 0.28, 0.1), (side, 4.9, -0.66), "#1A1A22")


def scene_for(name, shop, path):
    bpy.ops.wm.read_factory_settings(use_empty=True)
    materials.clear()
    scene = bpy.context.scene
    for piece in shop["Pieces"]:
        add(piece["Shape"], piece["Size"], piece["At"], piece["Turn"], material(piece["Color"], piece["Material"], piece["Alpha"]))
    keeper(shop["Keeper"], KEEPERS[name])
    displays = shop["Displays"] if isinstance(shop["Displays"], list) else []
    for index, at in enumerate(displays):
        color = ("#7CFF6B", "#FF78BE", "#59E8FF")[index]
        add("Ball", (1.7, 1.7, 1.7), (at[0], at[1] + 1.1, at[2]), (0, 0, 0), material(color, "Plastic", 0))
        for side in (-0.35, 0.35):
            add("Ball", (0.45, 0.45, 0.45), (at[0] + side, at[1] + 1.4, at[2] - 0.72), (0, 0, 0), material("#1A1A22", "Plastic", 0))
    add("Block", (200, 0.2, 200), (0, -0.12, 0), (0, 0, 0), material("#E6C38C", "Plastic", 0))

    world = bpy.data.worlds.new("w")
    scene.world = world
    world.use_nodes = True
    background = world.node_tree.nodes["Background"]
    background.inputs["Color"].default_value = (*rgb("#9FD4F5"), 1)
    background.inputs["Strength"].default_value = 0.75
    sun = bpy.data.objects.new("sun", bpy.data.lights.new("sun", "SUN"))
    sun.data.energy = 2.6
    sun.rotation_euler = (math.radians(-42), math.radians(25), 0)
    scene.collection.objects.link(sun)

    camera = bpy.data.objects.new("cam", bpy.data.cameras.new("cam"))
    camera.data.lens = 52
    scene.collection.objects.link(camera)
    scene.camera = camera
    eye = Vector((-19, 41, 21))
    camera.location = eye
    camera.rotation_euler = (Vector((0, 0, 6.6)) - eye).to_track_quat("-Z", "Y").to_euler()

    scene.render.engine = "BLENDER_EEVEE"
    scene.render.resolution_x = 960
    scene.render.resolution_y = 720
    scene.view_settings.view_transform = "Standard"
    scene.view_settings.exposure = -0.15
    scene.render.filepath = path
    bpy.ops.render.render(write_still=True)


def contact_sheet(paths):
    images = [bpy.data.images.load(path) for path in paths]
    width, height = images[0].size
    sheet = bpy.data.images.new("sheet", width * 2, height * 2, alpha=True)
    pixels = [0.0] * (width * 2 * height * 2 * 4)
    for index, image in enumerate(images):
        column, row = index % 2, 1 - index // 2
        source = list(image.pixels)
        for line in range(height):
            start = ((row * height + line) * width * 2 + column * width) * 4
            pixels[start : start + width * 4] = source[line * width * 4 : (line + 1) * width * 4]
    sheet.pixels = pixels
    sheet.filepath_raw = os.path.join(OUT, "lojas.png")
    sheet.file_format = "PNG"
    sheet.save()


with open(os.path.join(OUT, "lojas.json"), encoding="utf-8") as handle:
    SHOPS = json.load(handle)
rendered = []
for key in ("Sucateiro", "Cometa", "Colecionador", "Cosmico"):
    target = os.path.join(OUT, key + ".png")
    scene_for(key, SHOPS[key], target)
    rendered.append(target)
bpy.ops.wm.read_factory_settings(use_empty=True)
contact_sheet(rendered)
print("pronto", [TITLES[k] for k in TITLES])
