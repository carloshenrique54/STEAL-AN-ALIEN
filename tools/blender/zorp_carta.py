# Ilustrações da carta do Zorp: cinco cenas em traço de desenho e dois renders de referência (para
# comparar ferramentas de ilustração). Nada daqui vai para o jogo sem escolha.
# Uso: blender --background --factory-startup --python tools/blender/zorp_carta.py -- <pasta de saída>

import math
import os

import bpy
import numpy
from mathutils import Vector

here = os.path.dirname(os.path.abspath(__file__))
source = open(os.path.join(here, "zorp_bolha.py"), encoding="utf-8").read()
__file__ = os.path.join(here, "zorp_bolha.py")
# o modelo escolhido, sem as imagens de conferência nem a exportação
exec(source[: source.index("# ---------------------------------------------------------------- imagens")])

WIDTH, HEIGHT = 720, 900
scene = bpy.context.scene

# a bolha do arquivo é opaca (a transparência vem do jogo): aqui entra uma de vidro
for key in ("Bubble", "BubbleShine", "TrunkPlain", "TipPlain"):
    for o in groups.pop(key):
        bpy.data.objects.remove(o)
before = set(bpy.context.collection.objects)
glass("Bolha", bubble_at - Vector((0, 0, lift)), BUBBLE, "#CFF4FF", alpha=0.45)
groups["Bubble"] = [o for o in bpy.context.collection.objects if o not in before]
before = set(bpy.context.collection.objects)
zzz(-1.32, 1.7)
groups["Zzz"] = [o for o in bpy.context.collection.objects if o not in before]

ink = linear(INK)
for tag in ("L", "R"):
    for o in groups[f"Shut{tag}"]:
        for item in o.data.color_attributes["Col"].data:
            item.color = (*ink, 1)


def show(awake, sleepy_extras):
    hidden = {"ShutL", "ShutR"} if awake else {"EyeL", "EyeR"}
    if not sleepy_extras:
        hidden |= {"Bubble", "Zzz"}
    for key, members in groups.items():
        for o in members:
            o.hide_render = key in hidden


world = bpy.data.worlds.new("Ceu")
scene.world = world
world.use_nodes = True
background = world.node_tree.nodes["Background"]
background.inputs["Color"].default_value = (*linear("#BFD8FF"), 1)
background.inputs["Strength"].default_value = 0.8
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


def aim(position, target):
    view.location = Vector(position)
    view.rotation_euler = (Vector(target) - view.location).to_track_quat("-Z", "Y").to_euler()


scene.render.engine = "CYCLES"
scene.cycles.samples = 64
scene.cycles.use_denoising = True
scene.view_settings.view_transform = "Standard"
scene.render.film_transparent = True
scene.render.resolution_x, scene.render.resolution_y = WIDTH, HEIGHT
scene.render.image_settings.color_mode = "RGBA"


def render(name):
    scene.render.filepath = f"{OUT}/{name}.png"
    bpy.ops.render.render(write_still=True)
    image = bpy.data.images.load(scene.render.filepath, check_existing=False)
    pixels = numpy.empty(WIDTH * HEIGHT * 4, dtype=numpy.float32)
    image.pixels.foreach_get(pixels)
    bpy.data.images.remove(image)
    return pixels.reshape(HEIGHT, WIDTH, 4)


# ---------------------------------------------------------------- pintura em 2D (y = 0 embaixo)
ys, xs = numpy.mgrid[0:HEIGHT, 0:WIDTH].astype(numpy.float32)


def rgb(code):
    return numpy.array([int(code[i : i + 2], 16) / 255 for i in (1, 3, 5)], dtype=numpy.float32)


def mix(canvas, mask, color, amount=1.0):
    weight = numpy.clip(mask, 0, 1)[..., None] * amount
    canvas[..., :3] = canvas[..., :3] * (1 - weight) + rgb(color) * weight


def gradient(bottom, top):
    canvas = numpy.ones((HEIGHT, WIDTH, 4), dtype=numpy.float32)
    t = (ys / HEIGHT)[..., None]
    canvas[..., :3] = rgb(bottom) * (1 - t) + rgb(top) * t
    return canvas


def disc(canvas, x, y, radius, color, amount=1.0, soft=1.5):
    mix(canvas, (radius - numpy.hypot(xs - x, ys - y)) / soft + 0.5, color, amount)


def ring(canvas, x, y, radius, width, color, amount=1.0):
    mix(canvas, (width - numpy.abs(numpy.hypot(xs - x, ys - y) - radius)) / 1.5 + 0.5, color, amount)


def hill(canvas, base, height, wave, phase, color):
    edge = base + height * numpy.sin(xs / wave + phase)
    mix(canvas, (edge - ys) / 1.5 + 0.5, color)


def rays(canvas, x, y, count, color, amount):
    angle = numpy.arctan2(ys - y, xs - x)
    mix(canvas, numpy.sin(angle * count) * 12, color, amount)


def star(canvas, x, y, size, color):
    d = numpy.sqrt(numpy.abs(xs - x)) + numpy.sqrt(numpy.abs(ys - y))
    mix(canvas, (math.sqrt(size) - d) * 2, color)


def grow(mask, steps):
    result = mask.copy()
    for _ in range(steps):
        wider = result.copy()
        for axis, shift in ((0, 1), (0, -1), (1, 1), (1, -1)):
            wider = numpy.maximum(wider, numpy.roll(result, shift, axis))
        result = wider
    return result


def compose(canvas, art, shadow=True):
    """Desenho: cores em degraus, contorno escuro e borda branca de adesivo."""
    alpha = art[..., 3]
    solid = (alpha > 0.5).astype(numpy.float32)
    if shadow:
        rows, cols = numpy.nonzero(solid)
        cx, low = (cols.min() + cols.max()) / 2, rows.min()
        half = (cols.max() - cols.min()) / 2
        oval_mask = 1 - numpy.hypot((xs - cx) / (half * 1.05), (ys - low - 8) / 34)
        mix(canvas, oval_mask * 5, "#241638", 0.28)
    mix(canvas, grow(solid, 13), "#FFFFFF")
    mix(canvas, grow(solid, 6), "#163020")
    color = art[..., :3]
    value = color.max(axis=2, keepdims=True)
    stepped = (numpy.floor(value * 6) + 0.65) / 6
    toon = numpy.clip(color * (stepped / numpy.maximum(value, 1e-3)), 0, 1)
    toon = toon * 0.8 + color * 0.2
    canvas[..., :3] = canvas[..., :3] * (1 - alpha[..., None]) + toon * alpha[..., None]
    return canvas


def save(canvas, name):
    result = bpy.data.images.new(name, WIDTH, HEIGHT, alpha=True)
    result.pixels.foreach_set(numpy.ascontiguousarray(canvas).ravel())
    result.filepath_raw = f"{OUT}/{name}.png"
    result.file_format = "PNG"
    result.save()
    return canvas


random = numpy.random.default_rng(7)

# referências: o modelo como é, fundo branco
aim((2.6, -10.6, 3.2), (0, 0, 0.98))
for name, awake in (("referencia_acordado", True), ("referencia_dormindo", False)):
    show(awake=awake, sleepy_extras=not awake)
    for o in groups["Zzz"]:
        o.hide_render = True
    art = render(name)
    sheet = gradient("#FFFFFF", "#FFFFFF")
    sheet[..., :3] = sheet[..., :3] * (1 - art[..., 3:]) + art[..., :3] * art[..., 3:]
    save(sheet, name)

cards = []

# 1 - Soneca no deserto
show(awake=False, sleepy_extras=True)
aim((1.7, -12.6, 3.1), (-0.1, 0, 1.2))
art = render("carta1")
c = gradient("#FFD9A0", "#6FC3F2")
disc(c, 560, 700, 95, "#FFF6C8", 0.5, 70)
disc(c, 560, 700, 62, "#FFF1A8")
hill(c, 390, 38, 120, 1.0, "#E9A86A")
hill(c, 300, 30, 90, 3.6, "#F2BC78")
hill(c, 215, 16, 160, 0.4, "#F7CD8C")
cards.append(save(compose(c, art), "carta1"))

# 2 - Susto
show(awake=True, sleepy_extras=False)
aim((-2.4, -11.4, 1.7), (0, 0, 1.15))
art = render("carta2")
c = gradient("#FF8A3D", "#FFD23F")
rays(c, 360, 380, 16, "#FFF2B0", 0.55)
disc(c, 360, 380, 330, "#FFF6CF", 0.85, 220)
for k in range(11):
    a = k * 2 * math.pi / 11 + 0.3
    x, y, r = 360 + math.cos(a) * 300, 400 + math.sin(a) * 350, 9 + (k % 3) * 7
    disc(c, x, y, r, "#CFF4FF", 0.9)
    ring(c, x, y, r, 2.5, "#FFFFFF")
cards.append(save(compose(c, art), "carta2"))

# 3 - Noite estrelada
show(awake=False, sleepy_extras=True)
aim((0.6, -13.2, 2.3), (-0.15, 0, 1.4))
art = render("carta3")
c = gradient("#4B3A8C", "#0E1038")
for _ in range(70):
    disc(c, random.uniform(0, WIDTH), random.uniform(330, HEIGHT), random.uniform(1, 2.6), "#FFFFFF")
for x, y, s in ((90, 760, 30), (630, 640, 22), (170, 560, 16), (400, 840, 18)):
    star(c, x, y, s, "#FFF3B8")
disc(c, 575, 745, 110, "#BFB6FF", 0.35, 90)
disc(c, 575, 745, 70, "#FDF6D8")
disc(c, 545, 765, 62, "#1B1A4E")
hill(c, 300, 28, 110, 0.8, "#2E2462")
hill(c, 215, 14, 150, 3.0, "#3B2E72")
night = art.copy()
night[..., :3] *= numpy.array((0.86, 0.9, 1.0), dtype=numpy.float32)
cards.append(save(compose(c, night), "carta3"))

# 4 - De pertinho
show(awake=False, sleepy_extras=True)
for o in groups["Zzz"]:
    o.hide_render = True
aim((1.1, -8.2, 1.9), (0.12, 0, 0.92))
art = render("carta4")
c = gradient("#B8F4E0", "#9AD8FF")
for _ in range(26):
    x, y, r = random.uniform(0, WIDTH), random.uniform(0, HEIGHT), random.uniform(14, 62)
    disc(c, x, y, r, "#FFFFFF", 0.22)
    ring(c, x, y, r, 2.5, "#FFFFFF", 0.8)
    disc(c, x - r * 0.38, y + r * 0.4, r * 0.16, "#FFFFFF")
cards.append(save(compose(c, art, shadow=False), "carta4"))

# 5 - Ficha do laboratório
show(awake=True, sleepy_extras=False)
aim((2.3, -12.4, 3.4), (0, 0, 1.15))
art = render("carta5")
c = gradient("#0F3F46", "#16666B")
grid = numpy.maximum((2 - numpy.abs((xs % 60) - 30)) , (2 - numpy.abs((ys % 60) - 30)))
mix(c, grid, "#6FF7E0", 0.18)
for radius in (250, 320):
    ring(c, 360, 430, radius, 2, "#6FF7E0", 0.5)
disc(c, 360, 430, 290, "#9CFFEA", 0.22, 160)
plate = 1 - numpy.hypot((xs - 360) / 270, (ys - 235) / 62)
mix(c, plate * 60, "#2BD9C0", 0.9)
mix(c, (1 - numpy.hypot((xs - 360) / 225, (ys - 242) / 48)) * 50, "#C8FFF4")
cards.append(save(compose(c, art), "carta5"))

# folha com as cinco, numeradas por pontinhos no canto
gap = 24
folder = numpy.zeros((HEIGHT + gap * 2, WIDTH * 5 + gap * 6, 4), dtype=numpy.float32)
folder[:] = (0.09, 0.08, 0.14, 1)
for index, card in enumerate(cards):
    x = gap + index * (WIDTH + gap)
    folder[gap : gap + HEIGHT, x : x + WIDTH] = card
tall, wide = folder.shape[:2]
result = bpy.data.images.new("Folha", wide, tall, alpha=True)
result.pixels.foreach_set(folder.ravel())
result.filepath_raw = f"{OUT}/zorp_cartas.png"
result.file_format = "PNG"
result.save()
print("CARTAS OK")
