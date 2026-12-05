# O Zorp escolhido (opção "Bolha"): grava o zorp.fbx em peças separadas, o zorp_parts.luau e duas
# imagens de conferência (dormindo e acordado).
# Uso: blender --background --factory-startup --python tools/blender/zorp_bolha.py -- <pasta de saída>
# Olhos fechados saem brancos: a cor é a da peça no jogo (vermelho no Sombrio).

import os

import bpy
from mathutils import Vector

here = os.path.dirname(os.path.abspath(__file__))
source = open(os.path.join(here, "zorp_opcoes.py"), encoding="utf-8").read()
# ferramentas e formas das opções, sem a cena nem as opções em si
__file__ = os.path.join(here, "zorp_opcoes.py")
exec(source[: source.index("OPTIONS = {1:")])

INK = "#1F4D2B"
groups = {}


def group(name, build):
    before = set(bpy.context.collection.objects)
    result = build()
    groups[name] = [o for o in bpy.context.collection.objects if o not in before]
    return result


body = group(
    "Trunk",
    lambda: Body("Corpo", (0, 0, 0.78), (1.0, 0.94, 1.02), skin("#86E06A", "#E6FFC4", cheek="#FFA25C", top="#3FBF7E", center_z=0.78, belly_at=(-0.42, 0.72, 0.4), cheek_at=(0.68, -0.15)), gel(wide=0.34, ripple=0.09, tall=1.06), roughness=0.14),
)


def drop_shape(p):
    thin = 1 - 0.55 * smooth(-0.2, 1, p.z)
    return Vector((p.x * thin, p.y * thin, p.z))


group("Tip", lambda: blob("Gota", (0, 0, 1.87), (0.2, 0.2, 0.22), "#3FBF7E", shape=drop_shape, detail=3, roughness=0.14))

for side, tag in ((1, "L"), (-1, "R")):
    # L e R pelo lado do jogo (x do jogo = -x do Blender)
    x = -side * 0.4
    group(f"Shut{tag}", lambda: shut(body, x, 0.14, 0.2, WHITE))
    group(f"Eye{tag}", lambda: stuck_eye(body, x, 0.12, (0.21, 0.13, 0.24), "#2FA86A"))

group("Mouth", lambda: patch(body, "Boca", grin(-0.06, -0.24, 0.13, 0.1, 0.02), INK))

point, _ = body.at(0.14, -0.08)
bubble_at = point + Vector((0.2, -0.36, -0.06))
BUBBLE = 0.34
group("Bubble", lambda: blob("Bolha", bubble_at, (BUBBLE,) * 3, "#CFF4FF", detail=3, roughness=0.05))
group("BubbleShine", lambda: blob("Brilho", bubble_at + Vector((-0.38, -0.82, 0.42)) * BUBBLE, (BUBBLE * 0.17, BUBBLE * 0.08, BUBBLE * 0.17), WHITE, detail=2, glow=0.9))

# Pele das mutações: o mesmo corpo em tons de cinza claro, para a cor da peça aparecer pura
# (a cor do jogo multiplica a dos vértices: sobre o verde, o dourado saía verde-amarelado).
for key in ("Trunk", "Tip"):
    copies = []
    for o in groups[key]:
        copy = o.copy()
        copy.data = o.data.copy()
        bpy.context.collection.objects.link(copy)
        values = [0.2126 * d.color[0] + 0.7152 * d.color[1] + 0.0722 * d.color[2] for d in copy.data.color_attributes["Col"].data]
        # a pontinha tem uma cor só: usa a faixa do corpo
        if key == "Trunk":
            low, high = min(values), max(values)
        for item, value in zip(copy.data.color_attributes["Col"].data, values):
            shade = 0.62 + 0.38 * smooth(low, high, value)
            item.color = (shade, shade, shade, 1)
        copies.append(copy)
    groups[key + "Plain"] = copies

# assenta no chão
lift = min(v.co.z for o in groups["Trunk"] for v in o.data.vertices) - 0.03
for members in groups.values():
    for o in members:
        for v in o.data.vertices:
            v.co.z -= lift

# ---------------------------------------------------------------- imagens de conferência
scene = bpy.context.scene
before = set(bpy.context.collection.objects)
bm = bmesh.new()
bmesh.ops.create_grid(bm, x_segments=2, y_segments=2, size=40)
finish("Chao", bm, "#E9C79A", roughness=0.95)
world = bpy.data.worlds.new("Ceu")
scene.world = world
world.use_nodes = True
background = world.node_tree.nodes["Background"]
background.inputs["Color"].default_value = (*linear("#BFD8FF"), 1)
background.inputs["Strength"].default_value = 0.75
for direction, strength, color in (((0.5, 0.75, -0.65), 2.4, (1, 0.95, 0.88)), ((-0.8, 0.2, -0.3), 0.7, (0.8, 0.86, 1)), ((0.1, -0.8, -0.5), 1.8, (1, 0.8, 0.9))):
    light = bpy.data.lights.new("Sol", "SUN")
    light.energy, light.color = strength, color
    obj = bpy.data.objects.new("Sol", light)
    bpy.context.collection.objects.link(obj)
    obj.rotation_euler = Vector(direction).normalized().to_track_quat("-Z", "Y").to_euler()
camera = bpy.data.cameras.new("Camera")
camera.lens = 85
view = bpy.data.objects.new("Camera", camera)
bpy.context.collection.objects.link(view)
scene.camera = view
view.location = Vector((2.2, -10.5, 3.4))
view.rotation_euler = (Vector((0, 0, 0.95)) - view.location).to_track_quat("-Z", "Y").to_euler()
scene.render.engine = "CYCLES"
scene.cycles.samples = 48
scene.cycles.use_denoising = True
scene.view_settings.view_transform = "Standard"
scene.render.resolution_x = scene.render.resolution_y = 600
# nas imagens os olhos fechados são pintados com a tinta do jogo
ink = linear(INK)
saved = {}
for tag in ("L", "R"):
    for o in groups[f"Shut{tag}"]:
        layer = o.data.color_attributes["Col"]
        saved[o.name] = o
        for item in layer.data:
            item.color = (*ink, 1)
for name, hidden in (("dormindo", ("EyeL", "EyeR", "TrunkPlain", "TipPlain")), ("acordado", ("ShutL", "ShutR", "Bubble", "BubbleShine", "TrunkPlain", "TipPlain"))):
    for key, members in groups.items():
        for o in members:
            o.hide_render = key in hidden
    scene.render.filepath = f"{OUT}/zorp_{name}.png"
    bpy.ops.render.render(write_still=True)
for o in saved.values():
    for item in o.data.color_attributes["Col"].data:
        item.color = (1, 1, 1, 1)
for o in [o for o in bpy.context.collection.objects if o not in before]:
    bpy.data.objects.remove(o)

# ---------------------------------------------------------------- exportação para o Roblox
KEEP = {"Trunk": 0.7, "TrunkPlain": 0.7}
plain = bpy.data.materials.new("Cor")
lines = ["return {"]
total = 0
for name, members in groups.items():
    bpy.ops.object.select_all(action="DESELECT")
    for o in members:
        o.hide_render = False
        o.select_set(True)
    bpy.context.view_layer.objects.active = members[0]
    if len(members) > 1:
        bpy.ops.object.join()
    part = members[0]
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
    lines.append(
        f"\t{name} = {{ Center = {{ {-center.x:.3f}, {center.z - 1:.3f}, {center.y:.3f} }}, "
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
print(f"EXPORTADO {len(groups)} PECAS {total} TRIANGULOS")
