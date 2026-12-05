# Cinco propostas de visual para o Zorp, só para escolher (nada daqui vai para o jogo ainda).
# Uso: blender --background --factory-startup --python tools/blender/zorp_opcoes.py -- <pasta de saída> [números]
# Reaproveita as ferramentas do começo de zorp.py (cores nos vértices, elipsoides, tubos, cena).

import math
import os
import sys

import bmesh
import bpy
import numpy
from mathutils import Matrix, Vector
from mathutils.bvhtree import BVHTree

source = open(os.path.join(os.path.dirname(os.path.abspath(__file__)), "zorp.py"), encoding="utf-8").read()
# ferramentas de base: do começo até antes do corpo
exec(source[: source.index("# Corpo: gotinha gorda")])
# tubo de Bézier
exec(source[source.index("def tube(") : source.index('blob("Tail"')])

WANTED = [int(a) for a in sys.argv[sys.argv.index("--") + 2 :]] or [1, 2, 3, 4, 5]
Z = Vector((0, 0, 1))


class Body:
    """Corpo com a superfície da frente consultável, para colar olhos e bocas."""

    def __init__(self, name, center, size, paint, shape=None, **kwargs):
        self.center = Vector(center)
        obj = blob(name, center, size, paint, shape=shape, detail=5, **kwargs)
        self.tree = BVHTree.FromPolygons(
            [v.co.copy() for v in obj.data.vertices], [list(p.vertices) for p in obj.data.polygons]
        )

    def at(self, x, z):
        point, normal, _, _ = self.tree.ray_cast(Vector((x, -8, self.center.z + z)), Vector((0, 1, 0)))
        return point, normal


def basis(look):
    look = look.normalized()
    right = look.cross(Z).normalized()
    if right.x < 0:
        right = -right
    top = right.cross(look).normalized()
    if top.z < 0:
        top = -top
    return right, -look, top


def eye(name, center, look, size, iris, shine=1.0):
    axes = basis(look)
    right, back, top = axes
    center = Vector(center)

    def paint(co):
        height = (co - center).dot(top) / size[2]
        return linear(EYE).lerp(linear(iris), smooth(-0.05, -0.85, height))

    blob(name, center, size, paint, axes=axes, detail=4, roughness=0.08)
    for dx, dz, r in ((0.3, 0.38, 0.3), (-0.33, -0.35, 0.14)):
        x, z = dx * size[0], dz * size[2]
        depth = size[1] * math.sqrt(max(1 - dx * dx - dz * dz, 0.05))
        at = center + right * x - back * (depth + 0.004) + top * z
        blob(name + "b", at, (r * size[0] * shine, 0.022, r * size[2] * shine), WHITE, axes=axes, detail=2, glow=0.9)


def stuck_eye(body, x, z, size, iris, sink=0.3):
    point, normal = body.at(x, z)
    look = (normal + Vector((0, -0.9, 0))).normalized()
    eye("Olho", point - look * size[1] * sink, look, size, iris)


def patch(body, name, outline, color, lift=0.012, rings=6):
    middle = sum((Vector(p) for p in outline), Vector((0, 0))) / len(outline)
    bm = bmesh.new()

    def vertex(p):
        point, normal = body.at(p[0], p[1])
        return bm.verts.new(point + normal * lift)

    center = vertex(middle)
    previous = None
    for ring in range(1, rings + 1):
        current = [vertex(middle.lerp(Vector(p), ring / rings)) for p in outline]
        for i in range(len(outline)):
            j = (i + 1) % len(outline)
            if previous is None:
                bm.faces.new((center, current[i], current[j]))
            else:
                bm.faces.new((previous[i], current[i], current[j], previous[j]))
        previous = current
    return finish(name, bm, color)


def oval(x, z, rx, rz, count=28):
    return [(x + rx * math.cos(2 * math.pi * i / count), z + rz * math.sin(2 * math.pi * i / count)) for i in range(count)]


def grin(x, top, width, depth, curve, count=28):
    upper = [(x - width + 2 * width * i / count, top + curve * ((-1 + 2 * i / count) ** 2)) for i in range(count + 1)]
    lower = [
        (x + width * math.cos(math.pi * i / count), top + curve - (depth + curve) * math.sin(math.pi * i / count) ** 0.85)
        for i in range(1, count)
    ]
    return upper + lower


def line(body, name, points, radius, color, lift=0.01):
    """Traço sobre a pele (boca fechada, cílios)."""
    placed = []
    for x, z in points:
        point, normal = body.at(x, z)
        placed.append(point + normal * lift)
    tube(name, placed, radius, radius, color, sides=8, steps=18)


def skin(base, belly=None, cheek=BLUSH, top=None, center_z=0.0, belly_at=(-0.45, 0.65, 0.45), cheek_at=(0.66, -0.2)):
    def paint(co):
        x, z = co.x, co.z - center_z
        color = linear(base)
        if top:
            color = color.lerp(linear(top), smooth(0.15, 0.9, z))
        if belly and co.y < 0:
            d = math.hypot(x / belly_at[1], (z - belly_at[0]) / belly_at[2])
            color = color.lerp(linear(belly), smooth(1.1, 0.7, d))
        if cheek and co.y < 0:
            for side in (-1, 1):
                d = math.hypot((x - side * cheek_at[0]) / 0.22, (z - cheek_at[1]) / 0.13)
                color = color.lerp(linear(cheek), 0.8 * smooth(1.25, 0.35, d))
        return color

    return paint


def flat_bottom(limit, keep):
    def apply(p):
        if p.z < limit:
            p.z = limit + (p.z - limit) * keep
        return p

    return apply


# 1 - Soneca: gominha sonolenta de olhos meio fechados, antena comprida caída com a luz na cara.
def soneca():
    color = "#B7A6F5"

    def shape(p):
        wide = 1 + 0.22 * smooth(0.4, -0.6, p.z)
        p.x *= wide
        p.y *= wide
        return flat_bottom(-0.5, 0.45)(p)

    body = Body("Corpo", (0, 0, 0.78), (1.08, 0.98, 0.95), skin(color, "#EDE7FF", top="#8F7BE0", center_z=0.78, cheek_at=(0.68, -0.14)), shape)
    for side in (-1, 1):
        point, normal = body.at(side * 0.37, 0.1)
        look = (normal + Vector((0, -0.9, 0))).normalized()
        center = point - look * 0.05
        eye("Olho", center, look, (0.25, 0.14, 0.27), "#6C8CFF")
        right, back, top = basis(look)

        # pálpebra: calota da cor da pele cobrindo a metade de cima
        def lid(p):
            if p.z < 0:
                p.z *= 0.06
            return p

        blob("Palpebra", center + top * 0.03, (0.285, 0.185, 0.29), "#9D89E8", shape=lid, axes=(right, back, top))
        edge = [center + right * (0.285 * math.cos(a)) - back * (0.185 * math.sin(a)) + top * 0.025 for a in (math.pi * 0.98, math.pi * 0.7, math.pi * 0.3, math.pi * 0.02)]
        edge[1] -= back * 0.07
        edge[2] -= back * 0.07
        tube("Cilio", edge, 0.026, 0.026, "#3C2C73")
    patch(body, "Boca", oval(0.05, -0.27, 0.075, 0.095), MOUTH)
    patch(body, "Lingua", oval(0.05, -0.315, 0.048, 0.035), TONGUE, lift=0.022)
    tip = Vector((0.98, -0.72, 1.55))
    tube("Antena", [(0, 0, 1.66), (0.1, 0, 2.75), (1.25, -0.4, 2.65), tip], 0.13, 0.05, "#8F7BE0", sides=12, steps=26)
    blob("Pompom", tip + Vector((0.01, -0.01, -0.17)), (0.2, 0.2, 0.2), GLOW, glow=1.5)
    for side in (-1, 1):
        blob("Pata", (side * 0.55, -0.74, 0.12), (0.3, 0.3, 0.16), "#9D89E8")
    for x, z, r in ((1.35, 2.15, 0.09), (1.6, 2.5, 0.13)):
        for points in (((-1, 1), (1, 1)), ((1, 1), (-1, -1)), ((-1, -1), (1, -1))):
            a, b = (Vector((x + p[0] * r, -0.4, z + p[1] * r)) for p in points)
            tube("Z", [a, a.lerp(b, 0.33), a.lerp(b, 0.66), b], 0.028, 0.028, WHITE, sides=6, steps=3)


# 2 - Geleca: gelatina verde-limão de um olho só, escorrendo no chão, com um dentinho.
def geleca():
    def shape(p):
        wide = 1 + 0.2 * smooth(0.2, -0.8, p.z)
        p.x *= wide
        p.y *= wide
        if p.z > 0:
            p.z *= 1.16
        return flat_bottom(-0.55, 0.3)(p)

    body = Body("Corpo", (0, 0, 0.84), (0.98, 0.92, 1.05), skin("#8EE53F", "#E4FFA8", cheek="#FF9E4D", top="#3FC46B", center_z=0.84, cheek_at=(0.68, -0.3)), shape, roughness=0.18)
    for i, (angle, reach, r) in enumerate(((200, 0.98, 0.36), (250, 0.94, 0.27), (322, 0.99, 0.34), (20, 0.95, 0.3), (90, 0.92, 0.35), (150, 0.98, 0.25))):
        a = math.radians(angle)
        blob("Poca", (math.cos(a) * reach, math.sin(a) * reach, 0.075), (r, r, 0.13), "#7AD93A", roughness=0.18)
    point, normal = body.at(0, 0.28)
    center = point - Vector((0, -1, 0)) * 0.1
    blob("Branco", center, (0.5, 0.26, 0.5), WHITE, roughness=0.15)
    eye("Iris", center + Vector((0, -0.17, -0.02)), Vector((0, -1, 0)), (0.31, 0.13, 0.32), "#19B7C9")
    patch(body, "Boca", grin(0.03, -0.33, 0.26, 0.2, 0.07), "#1F4D2B")
    patch(body, "Dente", [(-0.12, -0.335), (0.03, -0.35), (0.0, -0.45), (-0.09, -0.45)], WHITE, lift=0.026)
    for side, lean in ((-1, 0.5), (1, 0.32)):
        tip = Vector((side * (0.45 + lean * 0.3), 0, 2.45 - lean * 0.2))
        tube("Haste", [(side * 0.3, 0, 1.85), (side * 0.36, 0, 2.1), (side * 0.42, 0, 2.25), tip], 0.085, 0.055, "#3FC46B")
        blob("Bolinha", tip, (0.13, 0.13, 0.13), "#FF9E4D", roughness=0.2)
    for at, r in (((-0.78, -0.66, 1.25), 0.085), ((-0.62, -0.8, 1.52), 0.05), ((0.86, -0.62, 0.72), 0.065)):
        blob("Bolha", at, (r, r, r), "#EFFFD0", roughness=0.1)


# 3 - Bocão: achatado e largo, olhos em cima de pedúnculos e uma bocona com duas presinhas.
def bocao():
    def shape(p):
        wide = 1 + 0.12 * smooth(0.3, -0.6, p.z)
        p.x *= wide
        return flat_bottom(-0.5, 0.45)(p)

    body = Body("Corpo", (0, 0, 0.68), (1.28, 1.0, 0.8), skin("#2FC7C0", "#D8FFF2", cheek="#FF7FA8", top="#1C8FA8", center_z=0.68, belly_at=(-0.55, 0.95, 0.42), cheek_at=(0.93, 0.0)), shape)
    patch(body, "Boca", grin(0, -0.02, 0.66, 0.46, 0.12), "#4A1040", rings=9)
    patch(body, "Lingua", oval(0.06, -0.31, 0.3, 0.1), TONGUE, lift=0.024)
    for side in (-1, 1):
        patch(body, "Presa", [(side * 0.45, 0.005), (side * 0.25, -0.012), (side * 0.34, -0.17)], WHITE, lift=0.032)
        tip = Vector((side * 0.62, -0.22, 1.93))
        tube("Haste", [(side * 0.45, -0.05, 1.28), (side * 0.43, -0.07, 1.55), (side * 0.52, -0.14, 1.75), tip], 0.2, 0.15, "#1C8FA8", sides=12)
        blob("Globo", tip, (0.37, 0.34, 0.37), "#E9FFFB", roughness=0.2)
        eye("Olho", tip + Vector((-side * 0.03, -0.25, -0.01)), Vector((0, -1, 0)), (0.23, 0.13, 0.25), "#FFB52E")
        blob("Pata", (side * 0.85, -0.7, 0.13), (0.36, 0.42, 0.15), "#1C8FA8")
        for k in (-1, 0, 1):
            blob("Dedo", (side * 0.85 + k * 0.2, -1.07 + abs(k) * 0.08, 0.09), (0.11, 0.12, 0.1), "#FF7FA8")
    for x, y, z, r in ((-0.3, -0.4, 1.38, 0.1), (0.12, -0.55, 1.34, 0.065), (0.3, -0.15, 1.46, 0.085)):
        blob("Pinta", (x, y, z), (r, r, 0.05), "#8A5BE0")


# 4 - Cogumelo: corpinho creme tímido debaixo de um chapelão alienígena com pintas que brilham.
def cogumelo():
    def shape(p):
        wide = 1 + 0.16 * smooth(0.3, -0.7, p.z)
        p.x *= wide
        p.y *= wide
        return flat_bottom(-0.6, 0.4)(p)

    body = Body("Corpo", (0, 0, 0.72), (0.74, 0.7, 0.8), skin("#FFEBD2", cheek="#FF8FA3", center_z=0.72, cheek_at=(0.5, -0.17)), shape)
    for side in (-1, 1):
        stuck_eye(body, side * 0.28, 0.04, (0.19, 0.12, 0.23), "#E0529C")
        blob("Pata", (side * 0.36, -0.5, 0.12), (0.24, 0.3, 0.15), "#F5D5B8")
        blob("Maozinha", (side * 0.22, -0.82, 0.42), (0.14, 0.12, 0.15), "#FFEBD2")
    line(body, "Boca", [(-0.09, -0.19), (-0.045, -0.235), (0.045, -0.235), (0.09, -0.19)], 0.022, MOUTH)

    def cap_shape(p):
        if p.z < 0:
            p.z *= 0.18
        else:
            p.z = p.z ** 0.85
        return p

    tilt = Matrix.Rotation(math.radians(-13), 3, "X") @ Matrix.Rotation(math.radians(9), 3, "Y")
    axes = (tilt @ Vector((1, 0, 0)), tilt @ Vector((0, 1, 0)), tilt @ Vector((0, 0, 1)))
    center = Vector((0, 0.06, 1.43))
    cap = (1.38, 1.3, 0.95)
    blob("Chapeu", center, cap, "#7A3FD1", shape=cap_shape, axes=axes, detail=5, roughness=0.4)
    blob("Forro", center - axes[2] * 0.08, (1.17, 1.1, 0.13), "#E9B8FF", axes=axes, detail=4)
    for lon, lat, r in ((-100, 28, 0.24), (-45, 55, 0.17), (-140, 58, 0.13), (-62, 18, 0.12), (10, 38, 0.2), (180, 30, 0.2), (80, 60, 0.18), (-90, 84, 0.12)):
        a, b = math.radians(lon), math.radians(lat)
        unit = Vector((math.cos(b) * math.cos(a), math.cos(b) * math.sin(a), math.sin(b) ** 0.85))
        local = Vector((unit.x * cap[0], unit.y * cap[1], unit.z * cap[2]))
        normal = Vector((unit.x / cap[0], unit.y / cap[1], unit.z / cap[2])).normalized()
        n = axes[0] * normal.x + axes[1] * normal.y + axes[2] * normal.z
        at = center + axes[0] * local.x + axes[1] * local.y + axes[2] * local.z
        side_axis = n.cross(Vector((0.3, 0.2, 1))).normalized()
        blob("Pinta", at, (r, r, 0.045), "#7DFFE0", axes=(side_axis, n.cross(side_axis), n), detail=3, glow=0.8)


# 5 - Orelhudo: três olhos, orelhonas molengas de arrastar e um redemoinho na testa.
def orelhudo():
    color = "#FFC93C"

    def shape(p):
        wide = 1 + 0.1 * smooth(0.5, -0.5, p.z)
        p.x *= wide
        p.y *= wide
        return flat_bottom(-0.6, 0.5)(p)

    body = Body("Corpo", (0, 0, 1.0), (0.92, 0.86, 0.9), skin(color, "#FFF1C2", cheek="#FF7A59", top="#FF9F2E", center_z=1.0, cheek_at=(0.6, -0.27)), shape)
    for side in (-1, 1):
        stuck_eye(body, side * 0.36, -0.02, (0.21, 0.13, 0.25), "#2FBF7A")
        blob("Pata", (side * 0.43, -0.53, 0.15), (0.27, 0.36, 0.2), "#FF9F2E")

        def ear(p, side=side):
            w = 0.55 + 0.45 * smooth(-1, 0.4, -p.z)
            p.x *= w
            return p

        tilt = Vector((-side * 0.8, 0, 0.6)).normalized()
        across = Vector((tilt.z, 0, -tilt.x))
        at = Vector((side * 1.38, 0.02, 1.02))
        blob("Orelha", at, (0.38, 0.13, 0.82), "#FF9F2E", shape=ear, axes=(across, Vector((0, 1, 0)), tilt), detail=4)
        blob("Dentro", at + Vector((side * 0.06, -0.1, -0.09)), (0.23, 0.06, 0.55), "#FF7FA8", shape=ear, axes=(across, Vector((0, 1, 0)), tilt), detail=3)
    stuck_eye(body, 0, 0.45, (0.17, 0.11, 0.2), "#2FBF7A")
    patch(body, "Boca", grin(0, -0.34, 0.13, 0.12, 0.035), MOUTH)
    patch(body, "Lingua", oval(0, -0.42, 0.065, 0.028), TONGUE, lift=0.022)
    spiral = [(0, 0, 1.86), (0.0, -0.05, 2.45), (0.62, -0.05, 2.5), (0.52, -0.05, 2.12)]
    tube("Topete", spiral, 0.15, 0.075, "#FF9F2E", sides=12, steps=22)
    tube("Ponta", [(0.52, -0.05, 2.12), (0.45, -0.05, 1.93), (0.22, -0.05, 2.0), (0.27, -0.05, 2.18)], 0.075, 0.025, "#FF9F2E", sides=10)


OPTIONS = {1: soneca, 2: geleca, 3: bocao, 4: cogumelo, 5: orelhudo}

scene = bpy.context.scene


def sun(direction, strength, color, angle):
    light = bpy.data.lights.new("Sol", "SUN")
    light.energy = strength
    light.color = color
    light.angle = math.radians(angle)
    obj = bpy.data.objects.new("Sol", light)
    scene.collection.objects.link(obj)
    obj.rotation_euler = Vector(direction).normalized().to_track_quat("-Z", "Y").to_euler()


bm = bmesh.new()
bmesh.ops.create_grid(bm, x_segments=2, y_segments=2, size=40)
finish("Chao", bm, "#E9C79A", roughness=0.95)
world = bpy.data.worlds.new("Ceu")
scene.world = world
world.use_nodes = True
background = world.node_tree.nodes["Background"]
background.inputs["Color"].default_value = (*linear("#BFD8FF"), 1)
background.inputs["Strength"].default_value = 0.75
sun((0.5, 0.75, -0.65), 2.4, (1, 0.95, 0.88), 25)
sun((-0.8, 0.2, -0.3), 0.7, (0.8, 0.86, 1), 60)
sun((0.1, -0.8, -0.5), 1.8, (1, 0.8, 0.9), 15)

camera = bpy.data.cameras.new("Camera")
camera.lens = 85
view = bpy.data.objects.new("Camera", camera)
scene.collection.objects.link(view)
scene.camera = view
position, target = Vector((2.4, -11.2, 3.9)), Vector((0, 0, 1.22))
view.location = position
view.rotation_euler = (target - position).to_track_quat("-Z", "Y").to_euler()
bpy.context.view_layer.update()

scene.render.engine = "CYCLES"
scene.cycles.samples = 64
scene.cycles.use_denoising = True
scene.view_settings.view_transform = "Standard"
SIDE = 700
scene.render.resolution_x = scene.render.resolution_y = SIDE


def number(value):
    """Número no canto, preso na frente da câmera."""
    for name, size, color, depth in (("Numero", 0.17, WHITE, 5.0),):
        curve = bpy.data.curves.new(name, "FONT")
        curve.body = str(value)
        curve.size = size
        curve.align_x = "CENTER"
        curve.offset = 0.0015
        text = bpy.data.objects.new(name, curve)
        bpy.context.collection.objects.link(text)
        ink = bpy.data.materials.new("Tinta")
        ink.use_nodes = True
        shader = ink.node_tree.nodes["Principled BSDF"]
        shader.inputs["Base Color"].default_value = (0, 0, 0, 1)
        shader.inputs["Emission Color"].default_value = (0.02, 0.01, 0.05, 1)
        shader.inputs["Emission Strength"].default_value = 1
        curve.materials.append(ink)
        text.matrix_world = view.matrix_world @ Matrix.Translation((-0.86, 0.76, -depth))


for index in WANTED:
    before = set(scene.collection.objects) | set(bpy.context.collection.objects)
    OPTIONS[index]()
    number(index)
    made = [o for o in bpy.context.collection.objects if o not in before]
    scene.render.filepath = f"{OUT}/opcao{index}.png"
    bpy.ops.render.render(write_still=True)
    triangles = sum(sum(len(p.vertices) - 2 for p in o.data.polygons) for o in made if o.type == "MESH")
    print(f"OPCAO {index}: {triangles} triangulos")
    for o in made:
        bpy.data.objects.remove(o)

# folha com as cinco: três em cima, duas embaixo
if len(WANTED) == 5:
    sheet = numpy.zeros((SIDE * 2, SIDE * 3, 4), dtype=numpy.float32)
    sheet[:] = (0.13, 0.11, 0.2, 1)
    for slot, (col, row) in enumerate(((0, 1), (1, 1), (2, 1), (0.5, 0), (1.5, 0))):
        image = bpy.data.images.load(f"{OUT}/opcao{slot + 1}.png")
        pixels = numpy.empty(SIDE * SIDE * 4, dtype=numpy.float32)
        image.pixels.foreach_get(pixels)
        x, y = int(col * SIDE), row * SIDE
        sheet[y : y + SIDE, x : x + SIDE] = pixels.reshape(SIDE, SIDE, 4)
        sheet[y : y + SIDE, x : x + 4] = (0.13, 0.11, 0.2, 1)
        sheet[y : y + 4, x : x + SIDE] = (0.13, 0.11, 0.2, 1)
    result = bpy.data.images.new("Folha", SIDE * 3, SIDE * 2, alpha=True)
    result.pixels.foreach_set(sheet.ravel())
    result.filepath_raw = f"{OUT}/zorp_opcoes.png"
    result.file_format = "PNG"
    result.save()
    print("FOLHA OK")
