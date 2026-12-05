# Modelo do Zorp no Blender, todo por script (piloto do visual fofo).
# Uso: blender --background --factory-startup --python tools/blender/zorp.py -- <pasta de saída> [export]
# Sem "export" renderiza as imagens; com ele grava o zorp.fbx (peças leves) e o zorp_parts.luau
# (centro e tamanho de cada peça em unidades do raio, nos eixos do jogo).
#
# Unidades: o raio do corpo vale 1, o chão fica em z = 0 e a frente é -Y. Cada peça é um objeto
# separado (para animar e para as mutações trocarem cores no Roblox) e as cores vão nos vértices.

import math
import sys

import bmesh
import bpy
from mathutils import Vector
from mathutils.bvhtree import BVHTree

OUT = sys.argv[sys.argv.index("--") + 1] if "--" in sys.argv else "."

SKIN = "#FFB9A0"
SKIN_LIGHT = "#FFE6D6"
SKIN_DEEP = "#F2917F"
BLUSH = "#FF6F91"
EYE = "#1B1030"
IRIS = "#7B4DD8"
WHITE = "#FFFFFF"
MOUTH = "#6B1F3A"
TONGUE = "#FF7F9E"
GLOW = "#FFE14D"
MINT = "#7FE8CF"


def linear(code):
    def channel(value):
        value /= 255
        return value / 12.92 if value <= 0.04045 else ((value + 0.055) / 1.055) ** 2.4

    return Vector([channel(int(code[i : i + 2], 16)) for i in (1, 3, 5)])


def smooth(edge0, edge1, value):
    t = min(max((value - edge0) / (edge1 - edge0), 0), 1)
    return t * t * (3 - 2 * t)


# tira o cubo, a luz e a câmera do arquivo inicial
for leftover in list(bpy.data.objects):
    bpy.data.objects.remove(leftover)

materials = {}


def material(roughness, glow=0.0):
    key = (roughness, glow)
    if key not in materials:
        mat = bpy.data.materials.new(f"m{len(materials)}")
        mat.use_nodes = True
        nodes, links = mat.node_tree.nodes, mat.node_tree.links
        shader = nodes["Principled BSDF"]
        colors = nodes.new("ShaderNodeAttribute")
        colors.attribute_name = "Col"
        links.new(colors.outputs["Color"], shader.inputs["Base Color"])
        shader.inputs["Roughness"].default_value = roughness
        if glow > 0:
            links.new(colors.outputs["Color"], shader.inputs["Emission Color"])
            shader.inputs["Emission Strength"].default_value = glow
        materials[key] = mat
    return materials[key]


def finish(name, bm, paint, roughness=0.55, glow=0.0):
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    mesh = bpy.data.meshes.new(name)
    bm.to_mesh(mesh)
    bm.free()
    for polygon in mesh.polygons:
        polygon.use_smooth = True
    layer = mesh.color_attributes.new(name="Col", type="FLOAT_COLOR", domain="POINT")
    for index, vertex in enumerate(mesh.vertices):
        color = paint(vertex.co) if callable(paint) else linear(paint)
        layer.data[index].color = (color[0], color[1], color[2], 1)
    mesh.materials.append(material(roughness, glow))
    obj = bpy.data.objects.new(name, mesh)
    bpy.context.collection.objects.link(obj)
    return obj


def blob(name, center, size, paint, shape=None, detail=4, axes=None, **kwargs):
    """Elipsoide liso; `shape` deforma a esfera unitária e `axes` orienta (x, fundo, cima)."""
    bm = bmesh.new()
    bmesh.ops.create_icosphere(bm, subdivisions=detail, radius=1)
    for vertex in bm.verts:
        p = shape(vertex.co.copy()) if shape else vertex.co.copy()
        local = Vector((p.x * size[0], p.y * size[1], p.z * size[2]))
        if axes:
            local = axes[0] * local.x + axes[1] * local.y + axes[2] * local.z
        vertex.co = Vector(center) + local
    return finish(name, bm, paint, **kwargs)


# Corpo: gotinha gorda, mais larga embaixo, com o fundo achatado.
BODY_CENTER = Vector((0, 0, 1.06))


def body_shape(p):
    wide = 1 + 0.13 * smooth(0.5, -0.5, p.z)
    p.x *= wide
    p.y *= wide
    if p.z < -0.55:
        p.z = -0.55 + (p.z + 0.55) * 0.62
    if p.z > 0.6:
        pull = smooth(0.6, 1.0, p.z)
        p.z += 0.015 * pull * pull
    return p


def body_color(co):
    local = co - BODY_CENTER
    color = linear(SKIN)
    # barriga clara na frente
    belly = math.hypot(local.x / 0.66, (local.z + 0.52) / 0.44)
    if local.y < 0:
        color = color.lerp(linear(SKIN_LIGHT), smooth(1.08, 0.72, belly))
    # bochechas esfumadas
    for side in (-1, 1):
        cheek = math.hypot((local.x - side * 0.66) / 0.23, (local.z + 0.22) / 0.14)
        if local.y < 0:
            color = color.lerp(linear(BLUSH), 0.85 * smooth(1.25, 0.35, cheek))
    # topo mais escuro
    color = color.lerp(linear(SKIN_DEEP), 0.55 * smooth(0.35, 0.95, local.z))
    return color


body = blob("Body", BODY_CENTER, (1.04, 0.96, 0.98), body_color, shape=body_shape, detail=5)
tree = BVHTree.FromPolygons(
    [v.co.copy() for v in body.data.vertices], [list(p.vertices) for p in body.data.polygons]
)


def on_body(x, z):
    """Ponto e normal da superfície da frente do corpo em (x, z relativos ao centro)."""
    origin = Vector((x, -5, BODY_CENTER.z + z))
    point, normal, _, _ = tree.ray_cast(origin, Vector((0, 1, 0)))
    return point, normal


def frame(normal):
    up = Vector((0, 0, 1))
    right = normal.cross(up).normalized() * -1
    if right.x < 0:
        right = -right
    top = right.cross(-normal).normalized()
    if top.z < 0:
        top = -top
    return right, -normal, top


for side, tag in ((-1, "L"), (1, "R")):
    point, normal = on_body(side * 0.37, 0.07)
    # os olhos olham quase para a frente
    look = (normal + Vector((0, -0.9, 0))).normalized()
    axes = frame(look)
    right, back, top = axes
    center = point - look * 0.045
    size = (0.255, 0.15, 0.3)

    def eye_color(co, center=center, top=top):
        height = (co - center).dot(top) / 0.3
        return linear(EYE).lerp(linear(IRIS), smooth(-0.05, -0.85, height))

    blob(f"Eye{tag}", center, size, eye_color, axes=axes, detail=4, roughness=0.08)

    def shine(name, dx, dz, rx, rz, center=center, axes=axes):
        right, back, top = axes
        depth = size[1] * math.sqrt(max(1 - (dx / size[0]) ** 2 - (dz / size[2]) ** 2, 0.05))
        at = center + right * dx - back * (depth + 0.004) + top * dz
        blob(name, at, (rx, 0.022, rz), WHITE, axes=axes, detail=2, roughness=0.3, glow=0.9)

    shine(f"ShineBig{tag}", 0.075, 0.115, 0.078, 0.09)
    shine(f"ShineSmall{tag}", -0.085, -0.105, 0.036, 0.038)


def decal(name, outline, lift, color, roughness=0.6, rings=5):
    """Forma 2D (x, z) colada na frente do corpo."""
    middle = sum((Vector(p) for p in outline), Vector((0, 0))) / len(outline)
    bm = bmesh.new()

    def vertex(p):
        point, normal = on_body(p[0], p[1])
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
    return finish(name, bm, color, roughness=roughness)


# Boca aberta sorrindo: borda de cima quase reta, embaixo uma meia-lua; língua no fundo.
def smile(width, top, depth, curve, count=24):
    upper = [(-width + 2 * width * i / count, top + curve * ((-1 + 2 * i / count) ** 2)) for i in range(count + 1)]
    lower = [
        (width * math.cos(math.pi * i / count), top + curve - (depth + curve) * math.sin(math.pi * i / count) ** 0.85)
        for i in range(1, count)
    ]
    return upper + lower


decal("Mouth", smile(0.155, -0.27, 0.155, 0.035), 0.012, MOUTH)
tongue = [
    (0.088 * math.cos(2 * math.pi * i / 32), -0.375 + 0.038 * math.sin(2 * math.pi * i / 32))
    for i in range(32)
]
decal("Tongue", tongue, 0.021, TONGUE)

# Três pintinhas de alienígena na testa (formas próprias: nos vértices ficariam serrilhadas).
for index, (x, z, r) in enumerate(((-0.42, 0.6, 0.095), (-0.23, 0.73, 0.058), (-0.57, 0.44, 0.048))):
    ring = [(x + r * math.cos(2 * math.pi * i / 24), z + r * math.sin(2 * math.pi * i / 24)) for i in range(24)]
    decal(f"Spot{index + 1}", ring, 0.008, "#EE8C80", rings=3)

# Patinhas gordas com dois dedinhos marcados.
for side, tag in ((-1, "L"), (1, "R")):

    def foot_shape(p):
        if p.z < 0:
            p.z *= 0.55
        if p.y < -0.45:
            groove = math.exp(-((p.x / 0.11) ** 2))
            p.y += 0.12 * groove * smooth(-0.45, -0.95, p.y)
        return p

    blob(f"Foot{tag}", (side * 0.47, -0.55, 0.17), (0.31, 0.4, 0.23), SKIN, shape=foot_shape, detail=4)

    def hand_shape(p):
        thin = 1 - 0.35 * smooth(-0.2, 1, p.z)
        p.x *= thin
        p.y *= thin
        return p

    # a ponta fina entra no corpo; a gorda fica solta, para baixo e para fora
    tilt = Vector((-side * 0.64, 0, 0.77)).normalized()
    across = Vector((tilt.z, 0, -tilt.x))
    blob(
        f"Hand{tag}",
        (side * 1.14, -0.24, 0.7),
        (0.21, 0.2, 0.31),
        SKIN,
        shape=hand_shape,
        axes=(across, Vector((0, 1, 0)), tilt),
        detail=3,
    )


def tube(name, points, radius0, radius1, color, sides=9, steps=14):
    """Tubo liso ao longo de uma curva de Bézier de quatro pontos."""
    p0, p1, p2, p3 = (Vector(p) for p in points)
    bm = bmesh.new()
    rings = []
    for s in range(steps + 1):
        t = s / steps
        u = 1 - t
        at = p0 * u**3 + p1 * 3 * u * u * t + p2 * 3 * u * t * t + p3 * t**3
        forward = ((p1 - p0) * u * u + (p2 - p1) * 2 * u * t + (p3 - p2) * t * t).normalized()
        a = forward.cross(Vector((0, 1, 0))).normalized()
        b = forward.cross(a)
        radius = radius0 + (radius1 - radius0) * t
        rings.append(
            [
                bm.verts.new(at + (a * math.cos(2 * math.pi * i / sides) + b * math.sin(2 * math.pi * i / sides)) * radius)
                for i in range(sides)
            ]
        )
    for s in range(steps):
        for i in range(sides):
            j = (i + 1) % sides
            bm.faces.new((rings[s][i], rings[s][j], rings[s + 1][j], rings[s + 1][i]))
    return finish(name, bm, color)


blob("Tail", (0, 0.99, 0.55), (0.17, 0.22, 0.17), SKIN_DEEP, detail=3)

tip = Vector((0.43, -0.06, 2.62))
tube("Antenna", [(0, 0, 2.0), (-0.02, 0, 2.38), (0.14, -0.02, 2.66), tip], 0.065, 0.038, SKIN_DEEP)
blob("AntennaBase", (0, 0, 2.045), (0.15, 0.15, 0.07), SKIN_DEEP, detail=3)
blob("Bulb", tip + Vector((0.07, -0.005, -0.02)), (0.15, 0.15, 0.15), GLOW, detail=3, roughness=0.25, glow=1.6)

# ---------------------------------------------------------------- exportação para o Roblox
GROUPS = {
    "Body": ["Body", "Spot1", "Spot2", "Spot3", "AntennaBase", "Tail"],
    "EyeL": ["EyeL", "ShineBigL", "ShineSmallL"],
    "EyeR": ["EyeR", "ShineBigR", "ShineSmallR"],
    "Mouth": ["Mouth", "Tongue"],
    "FootL": ["FootL"],
    "FootR": ["FootR"],
    "HandL": ["HandL"],
    "HandR": ["HandR"],
    "Antenna": ["Antenna"],
    "Bulb": ["Bulb"],
}
# Quanto sobra dos triângulos das peças pesadas.
KEEP = {"Body": 0.55, "FootL": 0.5, "FootR": 0.5}


def export():
    plain = bpy.data.materials.new("Cor")
    lines = ["return {"]
    total = 0
    for name, members in GROUPS.items():
        objects = [bpy.data.objects[m] for m in members]
        bpy.ops.object.select_all(action="DESELECT")
        for o in objects:
            o.select_set(True)
        bpy.context.view_layer.objects.active = objects[0]
        if len(objects) > 1:
            bpy.ops.object.join()
        part = objects[0]
        part.name = name
        part.data.name = name
        if name in KEEP:
            modifier = part.modifiers.new("Leve", "DECIMATE")
            modifier.ratio = KEEP[name]
            bpy.ops.object.modifier_apply(modifier=modifier.name)
        part.data.materials.clear()
        part.data.materials.append(plain)
        for polygon in part.data.polygons:
            polygon.material_index = 0
        points = [v.co for v in part.data.vertices]
        low = Vector([min(p[i] for p in points) for i in range(3)])
        high = Vector([max(p[i] for p in points) for i in range(3)])
        center, size = (low + high) / 2, high - low
        count = sum(len(p.vertices) - 2 for p in part.data.polygons)
        total += count
        # jogo: x = -x do Blender, y = altura a partir do centro do raio, frente em -z
        lines.append(
            f'\t{name} = {{ Center = {{ {-center.x:.3f}, {center.z - 1:.3f}, {center.y:.3f} }}, '
            f"Size = {{ {size.x:.3f}, {size.z:.3f}, {size.y:.3f} }} }},"
        )
        print(f"  {name}: {count}")
    lines.append("}")
    # meia volta: a frente (-Y) passa a +Y, que o FBX leva para a frente do Roblox
    for o in bpy.context.collection.objects:
        for v in o.data.vertices:
            v.co.x, v.co.y = -v.co.x, -v.co.y
    with open(f"{OUT}/zorp_parts.luau", "w", encoding="utf-8") as file:
        file.write("\n".join(lines) + "\n")
    bpy.ops.export_scene.fbx(
        filepath=f"{OUT}/zorp.fbx",
        object_types={"MESH"},
        colors_type="SRGB",
        add_leaf_bones=False,
        bake_space_transform=True,
        global_scale=1.0,
    )
    print(f"EXPORTADO {len(GROUPS)} PECAS {total} TRIANGULOS")


if "export" in sys.argv:
    export()
    sys.exit(0)

model = list(bpy.context.collection.objects)
triangles = sum(sum(len(p.vertices) - 2 for p in o.data.polygons) for o in model)
print(f"PECAS {len(model)} TRIANGULOS {triangles}")
for o in model:
    print(f"  {o.name}: {sum(len(p.vertices) - 2 for p in o.data.polygons)}")

# ---------------------------------------------------------------- cena para as imagens
scene = bpy.context.scene
for o in [o for o in scene.objects if o not in model]:
    bpy.data.objects.remove(o)


def instance(turn, x):
    root = bpy.data.objects.new("Giro", None)
    scene.collection.objects.link(root)
    for o in model:
        copy = o.copy()
        scene.collection.objects.link(copy)
        copy.parent = root
    root.location.x = x
    root.rotation_euler.z = math.radians(turn)


bm = bmesh.new()
bmesh.ops.create_grid(bm, x_segments=2, y_segments=2, size=40)
finish("Chao", bm, "#E9C79A", roughness=0.95)

world = bpy.data.worlds.new("Ceu")
scene.world = world
world.use_nodes = True
background = world.node_tree.nodes["Background"]
background.inputs["Color"].default_value = (*linear("#BFD8FF"), 1)
background.inputs["Strength"].default_value = 0.75


def sun(direction, strength, color, angle):
    light = bpy.data.lights.new("Sol", "SUN")
    light.energy = strength
    light.color = color
    light.angle = math.radians(angle)
    obj = bpy.data.objects.new("Sol", light)
    scene.collection.objects.link(obj)
    obj.rotation_euler = Vector(direction).normalized().to_track_quat("-Z", "Y").to_euler()


sun((0.5, 0.75, -0.65), 2.4, (1, 0.95, 0.88), 25)
sun((-0.8, 0.2, -0.3), 0.7, (0.8, 0.86, 1), 60)
sun((0.1, -0.8, -0.5), 1.8, (1, 0.8, 0.9), 15)

camera = bpy.data.cameras.new("Camera")
camera.lens = 85
eye = bpy.data.objects.new("Camera", camera)
scene.collection.objects.link(eye)
scene.camera = eye


def aim(position, target):
    eye.location = Vector(position)
    eye.rotation_euler = (Vector(target) - Vector(position)).to_track_quat("-Z", "Y").to_euler()


scene.render.engine = "CYCLES"
scene.cycles.samples = 96
scene.cycles.use_denoising = True
scene.view_settings.view_transform = "Standard"


def render(name, width, height):
    scene.render.resolution_x = width
    scene.render.resolution_y = height
    scene.render.filepath = f"{OUT}/{name}.png"
    bpy.ops.render.render(write_still=True)


# retrato de frente
for o in model:
    o.hide_render = False
aim((1.5, -9.2, 3.0), (0, 0, 1.32))
render("zorp_retrato", 1000, 1000)

# três ângulos lado a lado
for o in model:
    o.hide_render = True
for turn, x in ((0, -3.1), (-50, 0), (-130, 3.1)):
    instance(turn, x)
for o in scene.collection.objects:
    if o.parent and o.parent.name.startswith("Giro"):
        o.hide_render = False
aim((0, -23.5, 6.2), (0, 0, 1.25))
render("zorp_angulos", 1500, 700)
