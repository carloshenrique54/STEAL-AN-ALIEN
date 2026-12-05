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


# Regras do Zorp, valendo para as cinco: família Blob (uma peça gelatinosa, sem pernas nem braços,
# que respira e pula) e fuga Dorminhoco (minigame "Não acorde": sempre com sono, e com um sinal que
# possa reagir ao barulho). Comum: silhueta simples.


def gel(wide=0.3, floor=-0.55, ripple=0.06, tall=1.0):
    """Gota de gelatina assentada: base espalhada e levemente ondulada, topo redondo."""

    def apply(p):
        low = smooth(0.15, -0.75, p.z)
        angle = math.atan2(p.y, p.x)
        spread = 1 + wide * low + ripple * smooth(-0.35, -0.8, p.z) * math.sin(angle * 7)
        p.x *= spread
        p.y *= spread
        if p.z > 0:
            p.z *= tall
        if p.z < floor:
            p.z = floor + (p.z - floor) * 0.22
        return p

    return apply


def sleepy(body, x, z, size, iris, lid, ink, drop=0.06, sink=0.34):
    """Olho quase fechando: pálpebra pesada com cílio."""
    point, normal = body.at(x, z)
    look = (normal + Vector((0, -0.9, 0))).normalized()
    center = point - look * size[1] * sink
    eye("Olho", center, look, size, iris)
    right, back, top = basis(look)

    def half(p):
        if p.z < 0:
            p.z *= 0.06
        return p

    w, d, h = size[0] * 1.14, size[1] * 1.3, size[2] * 1.08
    edge_z = -drop
    blob("Palpebra", center + top * (edge_z + 0.01), (w, d, h + drop), lid, shape=half, axes=(right, back, top))
    edge = [center + right * (w * math.cos(t)) - back * (d * math.sin(t)) + top * edge_z for t in (math.pi, math.pi * 0.7, math.pi * 0.3, 0)]
    edge[1] -= back * d * 0.4
    edge[2] -= back * d * 0.4
    tube("Cilio", edge, 0.025, 0.025, ink, sides=8, steps=20)


def shut(body, x, z, width, ink):
    """Olho fechado, dormindo."""
    line(body, "Fechado", [(x - width, z + 0.03), (x - width * 0.5, z - 0.085), (x + width * 0.5, z - 0.085), (x + width, z + 0.03)], 0.03, ink, lift=0.015)


def glass(name, center, radius, color, alpha=0.42):
    obj = blob(name, center, (radius, radius, radius), color, detail=4)
    mat = bpy.data.materials.new("Vidro")
    mat.use_nodes = True
    shader = mat.node_tree.nodes["Principled BSDF"]
    shader.inputs["Base Color"].default_value = (*linear(color), 1)
    shader.inputs["Roughness"].default_value = 0.05
    shader.inputs["Alpha"].default_value = alpha
    shader.inputs["Emission Color"].default_value = (*linear(color), 1)
    shader.inputs["Emission Strength"].default_value = 0.25
    obj.data.materials[0] = mat
    blob(name + "Brilho", Vector(center) + Vector((-0.38, -0.82, 0.42)) * radius, (radius * 0.17, radius * 0.08, radius * 0.17), WHITE, detail=2, glow=0.9)


def zzz(x, z):
    for dx, dz, r in ((0, 0, 0.085), (0.27, 0.34, 0.125)):
        for points in (((-1, 1), (1, 1)), ((1, 1), (-1, -1)), ((-1, -1), (1, -1))):
            a, b = (Vector((x + dx + p[0] * r, -0.4, z + dz + p[1] * r)) for p in points)
            tube("Z", [a, a.lerp(b, 0.33), a.lerp(b, 0.66), b], 0.028, 0.028, WHITE, sides=6, steps=3)


# 1 - Pompom: a antena caída com a luz na ponta é o medidor de sono (apagada dormindo, vermelha no susto).
def pompom():
    body = Body("Corpo", (0, 0, 0.74), (1.02, 0.96, 0.98), skin("#B7A6F5", "#EDE7FF", top="#8F7BE0", center_z=0.74, belly_at=(-0.42, 0.72, 0.4), cheek_at=(0.68, -0.13)), gel(), roughness=0.3)
    for side in (-1, 1):
        sleepy(body, side * 0.37, 0.12, (0.24, 0.14, 0.26), "#6C8CFF", "#9D89E8", "#3C2C73")
    patch(body, "Boca", oval(0.03, -0.24, 0.07, 0.085), MOUTH)
    patch(body, "Lingua", oval(0.03, -0.28, 0.045, 0.032), TONGUE, lift=0.022)
    tip = Vector((0.98, -0.7, 1.52))
    tube("Antena", [(0, 0, 1.64), (0.1, 0, 2.72), (1.25, -0.4, 2.62), tip], 0.14, 0.05, "#8F7BE0", sides=12, steps=26)
    blob("Pompom", tip + Vector((0.01, -0.01, -0.17)), (0.2, 0.2, 0.2), GLOW, glow=1.5)
    zzz(1.35, 2.05)


# 2 - Bolha: bolha de sono no nariz, que cresce dormindo e estoura quando acorda.
def bolha():
    body = Body("Corpo", (0, 0, 0.78), (1.0, 0.94, 1.02), skin("#86E06A", "#E6FFC4", cheek="#FFA25C", top="#3FBF7E", center_z=0.78, belly_at=(-0.42, 0.72, 0.4), cheek_at=(0.68, -0.15)), gel(wide=0.34, ripple=0.09, tall=1.06), roughness=0.14)
    for side in (-1, 1):
        shut(body, side * 0.4, 0.14, 0.2, "#1F4D2B")
    patch(body, "Boca", grin(-0.06, -0.24, 0.13, 0.1, 0.02), "#1F4D2B")
    point, _ = body.at(0.14, -0.08)
    glass("Bolha", point + Vector((0.2, -0.36, -0.06)), 0.36, "#CFF4FF")
    blob("Gota", (0, 0, 1.87), (0.2, 0.2, 0.22), "#3FBF7E", shape=lambda p: Vector((p.x * (1 - 0.55 * smooth(-0.2, 1, p.z)), p.y * (1 - 0.55 * smooth(-0.2, 1, p.z)), p.z)), roughness=0.14)
    zzz(-1.35, 1.75)


# 3 - Pudim: gelatina com calda por cima servindo de coberta; um olho fechado e outro espiando.
def pudim():
    body = Body("Corpo", (0, 0, 0.72), (1.1, 1.02, 0.92), skin("#FFD98A", "#FFF3D1", cheek="#FF8C78", center_z=0.72, belly_at=(-0.42, 0.75, 0.4), cheek_at=(0.72, -0.18)), gel(wide=0.2, ripple=0.04), roughness=0.22)

    def syrup(p):
        angle = math.atan2(p.y, p.x)
        front = max(-math.sin(angle), 0) ** 6
        edge = 0.2 - 0.17 * math.sin(angle * 6 + 0.8) - 0.07 * math.sin(angle * 11) + 0.28 * front
        if p.z < edge:
            # abaixo da beirada a calda some para dentro do corpo
            ring = math.sqrt(1 - edge * edge) * (1 - 0.2 * smooth(0, 0.12, edge - p.z))
            p = Vector((math.cos(angle) * ring, math.sin(angle) * ring, edge))
        grow = 1 + 0.2 * smooth(0.15, -0.75, p.z)
        p.x *= grow
        p.y *= grow
        return p

    blob("Calda", (0, 0, 0.74), (1.15, 1.07, 0.96), "#B4622E", shape=syrup, detail=5, roughness=0.12)
    sleepy(body, -0.36, -0.01, (0.21, 0.13, 0.23), "#D9762B", "#F4BE6E", "#6B3A14", drop=0.015)
    shut(body, 0.37, -0.01, 0.19, "#6B3A14")
    line(body, "Boca", [(-0.1, -0.27), (-0.04, -0.33), (0.05, -0.22), (0.12, -0.28)], 0.022, MOUTH)
    blob("Cereja", (0.12, -0.06, 1.87), (0.22, 0.22, 0.2), "#E8364F", roughness=0.1)
    tube("Cabinho", [(0.12, -0.06, 2.04), (0.13, -0.06, 2.3), (0.3, -0.06, 2.42), (0.46, -0.06, 2.36)], 0.032, 0.025, "#4C8F3A", sides=8)
    zzz(-1.4, 1.85)


# 4 - Touca: o próprio topo da gelatina cai de lado como touca de dormir, com uma estrela na ponta.
def touca():
    body = Body("Corpo", (0, 0, 0.74), (1.02, 0.95, 0.94), skin("#79CFF5", "#E3F7FF", cheek="#FF86A8", top="#4A9BE0", center_z=0.74, belly_at=(-0.42, 0.72, 0.4), cheek_at=(0.68, -0.15)), gel(), roughness=0.22)
    for side in (-1, 1):
        sleepy(body, side * 0.37, 0.07, (0.24, 0.14, 0.27), "#7B4DD8", "#62B6EC", "#1E4B80", drop=0.035)
    patch(body, "Boca", grin(0, -0.25, 0.1, 0.075, 0.025), MOUTH)
    tube("Ponta", [(0, 0.05, 1.45), (-0.05, 0.05, 2.45), (-0.9, -0.05, 2.5), (-1.27, -0.2, 1.72)], 0.45, 0.075, "#4A9BE0", sides=18, steps=30)
    star = Vector((-1.31, -0.23, 1.5))
    blob("Miolo", star, (0.12, 0.1, 0.12), GLOW, glow=1.3)
    for k in range(5):
        a = math.pi / 2 + k * 2 * math.pi / 5
        d = Vector((math.cos(a), 0, math.sin(a)))
        tube("Raio", [star, star + d * 0.1, star + d * 0.18, star + d * 0.27], 0.085, 0.012, GLOW, sides=8, steps=6)
    zzz(1.25, 1.7)


# 5 - Brotinho: dorme afundado na areia como uma pedrinha, com um broto que levanta quando ele acorda.
def brotinho():
    body = Body("Corpo", (0, 0, 0.66), (1.12, 1.02, 0.9), skin("#FF9FB8", "#FFE3EA", cheek="#F0527E", top="#E9749A", center_z=0.66, belly_at=(-0.38, 0.75, 0.38), cheek_at=(0.72, -0.1)), gel(wide=0.26, floor=-0.5), roughness=0.4)
    for side in (-1, 1):
        shut(body, side * 0.39, 0.1, 0.19, "#6B1F3A")
    patch(body, "Boca", oval(0, -0.17, 0.06, 0.045), MOUTH)
    for angle, reach, r in ((205, 1.45, 0.3), (238, 1.5, 0.2), (305, 1.47, 0.26), (336, 1.52, 0.33), (25, 1.4, 0.28), (160, 1.42, 0.24)):
        a = math.radians(angle)
        blob("Areia", (math.cos(a) * reach, math.sin(a) * reach * 0.85, 0.03), (r, r, r * 0.55), "#D9A86C", detail=2, roughness=0.95)
    tube("Talo", [(0, 0, 1.5), (0, 0, 1.78), (0.05, 0, 1.92), (0.22, -0.03, 2.0)], 0.07, 0.045, "#5FB84A", sides=10)
    for side, tilt, length in ((-1, 0.25, 0.4), (1, -0.35, 0.46)):
        along = Vector((side * math.cos(tilt), 0, math.sin(tilt)))
        across = Vector((-along.z, 0, along.x))
        blob("Folha", Vector((0.2, -0.03, 2.0)) + along * length * 0.9, (length, 0.07, 0.2), "#7FD65A", axes=(along, Vector((0, 1, 0)), across), roughness=0.35)
    zzz(1.2, 1.55)


OPTIONS = {1: pompom, 2: bolha, 3: pudim, 4: touca, 5: brotinho}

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
