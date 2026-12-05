# Estilos de movimento do caçador (parado, andar, correr) num boneco com as juntas do R15, só para
# escolher: nada daqui vai para o jogo ainda.
# Uso: blender --background --factory-startup --python tools/blender/cacador.py -- <pasta de saída> [quadros]
# [quadros] ex.: "10,80,150" renderiza só esses como PNG; sem ele, o vídeo inteiro (MP4).
#
# Tudo é calculado no referencial do Roblox (X direita, Y cima, -Z frente), com os ângulos na ordem
# de CFrame.Angles, para os valores irem depois para o Transform das juntas sem conversão.
# Sinais: quadril, ombro e cotovelo positivos vão para a frente; joelho negativo dobra para trás;
# tronco negativo inclina para a frente; Z positivo leva o membro para a direita.

import math
import os
import sys

import bpy
from mathutils import Matrix, Vector

ARGS = sys.argv[sys.argv.index("--") + 1 :]
OUT = ARGS[0]
STILLS = [int(a) for a in ARGS[1].split(",")] if len(ARGS) > 1 else None

FPS = 24
SEGMENT = 4.0  # segundos de cada movimento no vídeo
SPEEDS = {"idle": 0.0, "walk": 16.0, "run": 22.0}
TITLES = {"idle": "PARADO", "walk": "ANDAR", "run": "CORRER"}
ORDER = ("idle", "walk", "run")

# Roblox -> Blender: giro de 90 graus em X.
TO_BLENDER = Matrix(((1, 0, 0, 0), (0, 0, -1, 0), (0, 1, 0, 0), (0, 0, 0, 1)))

# Peça: (pai, junta no pai, centro da peça em relação à junta, tamanho)
RIG = {
    "LowerTorso": (None, (0, 2.5, 0), (0, 0.2, 0), (1.9, 0.45, 1.0)),
    "UpperTorso": ("LowerTorso", (0, 0.4, 0), (0, 0.78, 0), (2.0, 1.55, 1.05)),
    "Head": ("UpperTorso", (0, 1.58, 0), (0, 0.62, 0), (1.25, 1.2, 1.2)),
    "RightUpperArm": ("UpperTorso", (1.18, 1.3, 0), (0.28, -0.45, 0), (0.55, 1.1, 0.7)),
    "RightLowerArm": ("RightUpperArm", (0.28, -0.95, 0), (0, -0.45, 0), (0.5, 0.95, 0.65)),
    "RightHand": ("RightLowerArm", (0, -0.95, 0), (0, -0.17, 0), (0.52, 0.35, 0.66)),
    "LeftUpperArm": ("UpperTorso", (-1.18, 1.3, 0), (-0.28, -0.45, 0), (0.55, 1.1, 0.7)),
    "LeftLowerArm": ("LeftUpperArm", (-0.28, -0.95, 0), (0, -0.45, 0), (0.5, 0.95, 0.65)),
    "LeftHand": ("LeftLowerArm", (0, -0.95, 0), (0, -0.17, 0), (0.52, 0.35, 0.66)),
    "RightUpperLeg": ("LowerTorso", (0.5, 0, 0), (0, -0.55, 0), (0.85, 1.15, 0.9)),
    "RightLowerLeg": ("RightUpperLeg", (0, -1.12, 0), (0, -0.52, 0), (0.78, 1.1, 0.82)),
    "RightFoot": ("RightLowerLeg", (0, -1.1, 0), (0, -0.14, -0.18), (0.82, 0.3, 1.15)),
    "LeftUpperLeg": ("LowerTorso", (-0.5, 0, 0), (0, -0.55, 0), (0.85, 1.15, 0.9)),
    "LeftLowerLeg": ("LeftUpperLeg", (0, -1.12, 0), (0, -0.52, 0), (0.78, 1.1, 0.82)),
    "LeftFoot": ("LeftLowerLeg", (0, -1.1, 0), (0, -0.14, -0.18), (0.82, 0.3, 1.15)),
}

SKIN = "#FFD2A1"
COLORS = {
    "LowerTorso": "#2F3A5C",
    "UpperTorso": "#EEF3FF",
    "Head": SKIN,
    "UpperArm": "#EEF3FF",
    "LowerArm": "#EEF3FF",
    "Hand": SKIN,
    "UpperLeg": "#2F3A5C",
    "LowerLeg": "#2F3A5C",
    "Foot": "#1A1C26",
}


def wave(phase, shift=0.0):
    return math.sin((phase + shift) * 2 * math.pi)


def bump(phase, shift=0.0):
    return max(0.0, wave(phase, shift))


def legs(pose, phase, swing, bend, base_hip=0.0, base_knee=0.0, spread=0.0):
    for side, shift, out in (("Right", 0.0, spread), ("Left", 0.5, -spread)):
        hip = base_hip + swing * wave(phase, shift)
        # O joelho dobra enquanto a perna vem para a frente.
        knee = base_knee - bend * bump(phase, shift + 0.22) - 6
        pose[side + "UpperLeg"] = (hip, 0, out)
        pose[side + "LowerLeg"] = (knee, 0, 0)
        # O pé tenta ficar plano.
        pose[side + "Foot"] = (-(hip + knee) * 0.75, 0, 0)


def arm(pose, side, pitch, elbow, out=0.0, yaw=0.0, wrist=0.0):
    sign = 1 if side == "Right" else -1
    pose[side + "UpperArm"] = (pitch, yaw * sign, out * sign)
    pose[side + "LowerArm"] = (elbow, 0, 0)
    pose[side + "Hand"] = (wrist, 0, 0)


def tool_arm(pose, pitch, elbow, lean, out=4.0, tip=0.0):
    """Braço da ferramenta: o punho compensa o resto para o cano ficar quase nivelado."""
    arm(pose, "Right", pitch, elbow, out, wrist=tip - (pitch + elbow + lean))


# --- 1: desenho animado: passos com pulinho, braço solto, corrida bem inclinada ---
def cartoon(kind, phase, time):
    pose = {}
    if kind == "idle":
        breath = wave(time / 1.8)
        lean = -2 + 1.5 * breath
        pose["LowerTorso"] = (0, 6 * wave(time / 3.6), 2.5 * wave(time / 3.6))
        pose["UpperTorso"] = (lean, 0, -2 * wave(time / 3.6))
        pose["Head"] = (3 - 3 * breath, 14 * wave(time / 4.0), 5 * wave(time / 2.7))
        tool_arm(pose, 12 + 4 * breath, 48, lean, 12)
        arm(pose, "Left", 4, 18 + 6 * breath, 15 + 5 * breath)
        legs(pose, 0.0, 0, 0, 2, -4 + 5 * breath, 5)
        return pose, 0.0
    if kind == "walk":
        lean = -6
        pose["LowerTorso"] = (0, 9 * wave(phase), 4 * wave(phase))
        pose["UpperTorso"] = (lean + 3 * wave(phase * 2, 0.1), -16 * wave(phase), -3 * wave(phase))
        pose["Head"] = (5 + 5 * wave(phase * 2, 0.2), 8 * wave(phase), 6 * wave(phase, 0.1))
        tool_arm(pose, 10 - 14 * wave(phase), 50, lean, 12)
        arm(pose, "Left", 45 * wave(phase), 28 + 20 * bump(phase), 14)
        legs(pose, phase, 40, 62, 4, 0, 2)
        return pose, 0.38 * abs(wave(phase, 0.0))
    lean = -22
    pose["LowerTorso"] = (-6, 12 * wave(phase), 3 * wave(phase))
    pose["UpperTorso"] = (lean + 5 * wave(phase * 2), -22 * wave(phase), 0)
    pose["Head"] = (18, 10 * wave(phase), 4 * wave(phase))
    tool_arm(pose, 18 - 34 * wave(phase), 62, lean - 6, 16)
    arm(pose, "Left", 10 + 78 * wave(phase), 80 + 15 * wave(phase), 16)
    legs(pose, phase, 62, 105, 14, -8)
    return pose, 0.7 * abs(wave(phase))


# --- 2: cientista maluco: curvado, passinhos afobados, braço livre agitado ---
def mad(kind, phase, time):
    pose = {}
    if kind == "idle":
        twitch = max(0.0, wave(time / 2.0)) ** 6
        lean = -20
        pose["LowerTorso"] = (-4, 0, 3 * wave(time / 2.4))
        pose["UpperTorso"] = (lean + 2 * wave(time / 0.9), 5 * wave(time / 2.4), 0)
        pose["Head"] = (24 - 8 * twitch, 38 * math.copysign(abs(wave(time / 3.2)) ** 0.35, wave(time / 3.2)), 14 * twitch)
        tool_arm(pose, 24, 66, lean - 4, 8)
        # A mão livre tamborila os dedos no ar.
        arm(pose, "Left", 42 + 5 * wave(time / 0.35), 86 + 9 * wave(time / 0.27), 6, -22, 20 * wave(time / 0.22))
        legs(pose, 0.0, 0, 0, 14, -24, 4)
        return pose, 0.0
    if kind == "walk":
        steps = phase * 1.5
        lean = -26
        pose["LowerTorso"] = (-6, 7 * wave(steps), 7 * wave(steps))
        pose["UpperTorso"] = (lean + 4 * wave(steps * 2), -9 * wave(steps), -6 * wave(steps))
        pose["Head"] = (30 + 4 * wave(steps * 2, 0.25), 12 * wave(steps / 1.5), -8 * wave(steps))
        tool_arm(pose, 26 - 6 * wave(steps), 64, lean - 6, 12)
        arm(pose, "Left", 50 + 20 * wave(steps), 92 + 14 * wave(steps * 2), 14 + 8 * wave(steps * 2), -15, 25 * wave(steps * 2))
        legs(pose, steps, 30, 55, 18, -26, 5)
        return pose, 0.18 * abs(wave(steps))
    steps = phase * 1.25
    lean = -24
    pose["LowerTorso"] = (-6, 12 * wave(steps), 9 * wave(steps))
    pose["UpperTorso"] = (lean + 6 * wave(steps * 2), -15 * wave(steps), -8 * wave(steps))
    pose["Head"] = (26 + 6 * wave(steps * 2), 22 * wave(steps / 2), -10 * wave(steps))
    tool_arm(pose, 40 + 22 * wave(steps * 2, 0.2), 45, lean - 6, 28, 10 * wave(steps * 2))
    # Braço livre girando no alto.
    arm(pose, "Left", 120 + 45 * wave(steps * 2), 35 + 30 * wave(steps * 2, 0.25), 45 + 30 * wave(steps * 2, 0.25))
    legs(pose, steps, 52, 100, 18, -18, 8)
    return pose, 0.45 * abs(wave(steps))


# --- 3: agente sorrateiro: abaixado, passos longos e controlados, ferramenta sempre pronta ---
def sneaky(kind, phase, time):
    pose = {}
    if kind == "idle":
        scan = wave(time / 4.0)
        lean = -14
        pose["LowerTorso"] = (-2, -26 + 10 * scan, 0)
        pose["UpperTorso"] = (lean + wave(time / 2.0), 12 * scan, 0)
        pose["Head"] = (14, 24 + 30 * wave(time / 4.0, 0.08), 0)
        arm(pose, "Right", 38, 52, 6, 4, -(38 + 52 + lean - 2))
        arm(pose, "Left", 62, 42, -6, -36, -10)
        pose["RightUpperLeg"] = (16, 0, 9)
        pose["RightLowerLeg"] = (-52, 0, 0)
        pose["RightFoot"] = (34, 0, 0)
        pose["LeftUpperLeg"] = (52, 0, -9)
        pose["LeftLowerLeg"] = (-64, 0, 0)
        pose["LeftFoot"] = (14, 0, 0)
        return pose, 0.0
    if kind == "walk":
        lean = -18
        pose["LowerTorso"] = (-4, 8 * wave(phase), 0)
        pose["UpperTorso"] = (lean + 2 * wave(phase * 2), -10 * wave(phase), 0)
        pose["Head"] = (18, 4 * wave(phase), 0)
        arm(pose, "Right", 34 + 3 * wave(phase * 2), 56, 6, 4, -(34 + 56 + lean - 4))
        arm(pose, "Left", 52 + 8 * wave(phase), 50, -4, -34, -8)
        legs(pose, phase, 36, 54, 30, -40, 3)
        return pose, 0.1 * abs(wave(phase))
    lean = -34
    pose["LowerTorso"] = (-8, 10 * wave(phase), 0)
    pose["UpperTorso"] = (lean + 3 * wave(phase * 2), -14 * wave(phase), 0)
    pose["Head"] = (34, 6 * wave(phase), 0)
    # Ferramenta junto ao corpo, braço livre cortando o ar para trás.
    arm(pose, "Right", 16 + 8 * wave(phase), 74, 10, 6, -(16 + 74 + lean - 8) - 6)
    arm(pose, "Left", -55 + 38 * wave(phase), 30 + 14 * bump(phase), 22)
    legs(pose, phase, 60, 96, 26, -22)
    return pose, 0.3 * abs(wave(phase))


STYLES = (("1  DESENHO ANIMADO", cartoon), ("2  CIENTISTA MALUCO", mad), ("3  AGENTE SORRATEIRO", sneaky))
CYCLE = {"idle": 1.0, "walk": 0.62, "run": 0.5}


def rotation(angles):
    x, y, z = (math.radians(a) for a in angles)
    return Matrix.Rotation(x, 4, "X") @ Matrix.Rotation(y, 4, "Y") @ Matrix.Rotation(z, 4, "Z")


def solve(pose):
    """Centro de cada peça no referencial do boneco, sem o ajuste de altura."""
    joints, parts = {}, {}
    for name, (parent, joint, center, _) in RIG.items():
        base = joints[parent] if parent else Matrix.Identity(4)
        frame = base @ Matrix.Translation(joint) @ rotation(pose.get(name, (0, 0, 0)))
        joints[name] = frame
        parts[name] = frame @ Matrix.Translation(center)
    return parts


def sole(parts):
    """Altura do ponto mais baixo dos pés."""
    low = math.inf
    for name in ("RightFoot", "LeftFoot"):
        size = RIG[name][3]
        for dx in (-1, 1):
            for dy in (-1, 1):
                for dz in (-1, 1):
                    corner = parts[name] @ Vector((dx * size[0] / 2, dy * size[1] / 2, dz * size[2] / 2))
                    low = min(low, corner.y)
    return low


# --- cena ---
def srgb(code):
    values = [int(code[i : i + 2], 16) / 255 for i in (1, 3, 5)]
    return [v / 12.92 if v <= 0.04045 else ((v + 0.055) / 1.055) ** 2.4 for v in values]


materials = {}


def material(code):
    if code not in materials:
        new = bpy.data.materials.new(code)
        new.diffuse_color = (*srgb(code), 1)
        materials[code] = new
    return materials[code]


bpy.ops.wm.read_factory_settings(use_empty=True)
scene = bpy.context.scene


def box(name, size, color, bevel=0.12):
    """Caixa com o tamanho dado em eixos do Roblox, presa à origem."""
    hx, hy, hz = (s / 2 for s in size)
    corners = [Vector((x, y, z)) for x in (-hx, hx) for y in (-hy, hy) for z in (-hz, hz)]
    faces = [(0, 1, 3, 2), (4, 6, 7, 5), (0, 4, 5, 1), (2, 3, 7, 6), (0, 2, 6, 4), (1, 5, 7, 3)]
    mesh = bpy.data.meshes.new(name)
    mesh.from_pydata([tuple(TO_BLENDER @ c) for c in corners], [], faces)
    mesh.materials.append(material(color))
    obj = bpy.data.objects.new(name, mesh)
    scene.collection.objects.link(obj)
    if bevel > 0:
        modifier = obj.modifiers.new("Canto", "BEVEL")
        modifier.width = min(bevel, min(size) * 0.3)
        modifier.segments = 3
    return obj


# Enfeites presos a uma peça: (peça, deslocamento, tamanho, cor)
EXTRAS = [
    ("Head", (0.26, 0.08, -0.61), (0.16, 0.26, 0.06), "#14161E"),
    ("Head", (-0.26, 0.08, -0.61), (0.16, 0.26, 0.06), "#14161E"),
    ("Head", (0, -0.27, -0.61), (0.42, 0.1, 0.06), "#8A2F3C"),
    ("Head", (0, 0.66, 0.06), (1.38, 0.34, 1.34), "#4A3A8C"),
    ("UpperTorso", (0, 0.1, -0.54), (0.16, 1.3, 0.05), "#00C8E6"),
    ("UpperTorso", (0, 0.05, 0.85), (1.35, 1.55, 0.6), "#7CF03C"),
    ("UpperTorso", (0, 0.9, 0.85), (1.45, 0.2, 0.68), "#2F3A5C"),
    ("UpperTorso", (0, -0.8, 0.85), (1.45, 0.2, 0.68), "#2F3A5C"),
    # Arpão, com a origem na mão e a frente em -Z (Logic/GearLayout).
    ("RightHand", (0, -0.1, -0.05), (0.3, 0.75, 0.35), "#23263A"),
    ("RightHand", (0, 0.26, -0.55), (0.52, 0.56, 1.6), "#FF8C1A"),
    ("RightHand", (0, 0.2, 0.48), (0.38, 0.42, 0.5), "#23263A"),
    ("RightHand", (0, 0.3, -1.98), (0.28, 0.28, 1.3), "#B8C4D6"),
    ("RightHand", (0.37, 0.2, -0.35), (0.22, 0.7, 0.7), "#B8C4D6"),
    ("RightHand", (0, 0.3, -2.75), (0.36, 0.36, 0.36), "#00E5FF"),
]


class Hunter:
    def __init__(self, title, style, x, yaw):
        self.style = style
        self.place = Matrix.Translation((x, 0, 0)) @ Matrix.Rotation(math.radians(yaw), 4, "Y")
        self.parts = {}
        for name, (_, _, _, size) in RIG.items():
            key = name.replace("Right", "").replace("Left", "") if name not in COLORS else name
            self.parts[name] = box(name, size, COLORS[key], 0.3 if name == "Head" else 0.16)
        self.extras = [(part, Matrix.Translation(at), box(part + "x", size, color, 0.07)) for part, at, size, color in EXTRAS]
        self.stripes = [box("Faixa", (3.2, 0.04, 0.35), "#C99A62", 0) for _ in range(5)]
        text(title, (x, 7.55, 0), 0.5, "#0B1020")

    def pose(self, frame, kind, phase, time, travelled):
        angles, lift = self.style(kind, phase, time)
        parts = solve(angles)
        ground = Matrix.Translation((0, lift - sole(parts), 0))
        for name, obj in self.parts.items():
            put(obj, self.place @ ground @ parts[name], frame)
        for part, offset, obj in self.extras:
            put(obj, self.place @ ground @ parts[part] @ offset, frame)
        span = 10.0
        for index, stripe in enumerate(self.stripes):
            # O chão passa para trás na velocidade do jogo.
            z = (index * span / len(self.stripes) + travelled) % span - span / 2
            put(stripe, self.place @ Matrix.Translation((0, 0.02, z)), frame)


def put(obj, matrix, frame):
    obj.matrix_world = TO_BLENDER @ matrix @ TO_BLENDER.inverted()
    obj.rotation_mode = "QUATERNION"
    location, turn, _ = obj.matrix_world.decompose()
    obj.location, obj.rotation_quaternion = location, turn
    obj.keyframe_insert("location", frame=frame)
    obj.keyframe_insert("rotation_quaternion", frame=frame)


def look_at(obj, position, target):
    position = TO_BLENDER @ Vector(position)
    target = TO_BLENDER @ Vector(target)
    obj.location = position
    obj.rotation_euler = (target - position).to_track_quat("-Z", "Y").to_euler()


camera = bpy.data.cameras.new("Camera")
camera.type = "ORTHO"
camera.ortho_scale = 20.5
view = bpy.data.objects.new("Camera", camera)
scene.collection.objects.link(view)
scene.camera = view
EYE, TARGET = (0, 11, -30), (0, 3.9, 0)
look_at(view, EYE, TARGET)
bpy.context.view_layer.update()


def text(content, at, size, color):
    curve = bpy.data.curves.new(content, "FONT")
    curve.body = content
    curve.size = size
    curve.align_x = "CENTER"
    curve.offset = size * 0.025
    curve.materials.append(material(color))
    obj = bpy.data.objects.new(content, curve)
    scene.collection.objects.link(obj)
    obj.location = TO_BLENDER @ Vector(at)
    obj.rotation_euler = view.rotation_euler
    return obj


box("Chao", (60, 0.1, 40), "#E9C79A", 0).location.z = -0.06
# A câmera olha de -Z para +Z: o +X do mundo fica à esquerda da tela. Virados para mostrar o passo
# quase de lado e ainda ver o rosto.
hunters = [Hunter(title, style, 6.6 - index * 6.6, 55) for index, (title, style) in enumerate(STYLES)]
captions = {kind: text(TITLES[kind], (0, 9.05, 0), 0.9, "#1B2250") for kind in ORDER}

total = int(SEGMENT * FPS) * len(ORDER)
scene.frame_start, scene.frame_end = 1, total
travelled = 0.0
for frame in range(1, total + 1):
    index = (frame - 1) // int(SEGMENT * FPS)
    kind = ORDER[index]
    time = (frame - 1) / FPS - index * SEGMENT
    phase = (time / CYCLE[kind]) % 1.0
    travelled += SPEEDS[kind] / FPS
    for hunter in hunters:
        hunter.pose(frame, kind, phase, time, travelled)
    for name, caption in captions.items():
        caption.hide_render = name != kind
        caption.keyframe_insert("hide_render", frame=frame)

world = bpy.data.worlds.new("Ceu")
scene.world = world
world.color = srgb("#6FB7E8")
scene.render.engine = "BLENDER_WORKBENCH"
shading = scene.display.shading
shading.light = "STUDIO"
shading.color_type = "MATERIAL"
shading.show_shadows = True
shading.shadow_intensity = 0.35
shading.show_object_outline = True
shading.object_outline_color = (0.02, 0.02, 0.04)
shading.background_type = "WORLD"
scene.display.light_direction = (0.3, 0.2, 0.9)
scene.view_settings.view_transform = "Standard"
# A luz do Workbench escurece as cores.
scene.view_settings.exposure = 0.6
scene.render.film_transparent = False
scene.render.resolution_x, scene.render.resolution_y = 1280, 720
scene.render.fps = FPS

os.makedirs(OUT, exist_ok=True)
if STILLS:
    for frame in STILLS:
        scene.frame_set(frame)
        scene.render.filepath = f"{OUT}/quadro{frame:03d}.png"
        bpy.ops.render.render(write_still=True)
else:
    settings = scene.render.image_settings
    if hasattr(settings, "media_type"):
        settings.media_type = "VIDEO"
    settings.file_format = "FFMPEG"
    scene.render.ffmpeg.format = "MPEG4"
    scene.render.ffmpeg.codec = "H264"
    scene.render.ffmpeg.constant_rate_factor = "HIGH"
    scene.render.filepath = f"{OUT}/cacador_estilos.mp4"
    bpy.ops.render.render(animation=True)
print("PRONTO")
