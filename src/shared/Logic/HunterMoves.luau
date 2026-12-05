--!strict
-- Poses do caçador (puro). Andar e correr em "desenho animado", parado em "cientista maluco": a
-- mistura escolhida na prévia do Blender (tools/blender/cacador.py), depois com as pernas mais
-- a prumo, a pedido do usuário no jogo.
--
-- Cada junta é {x, y, z} em graus, na ordem de CFrame.Angles. Quadril, ombro e cotovelo positivos
-- vão para a frente; joelho negativo dobra; tronco negativo inclina para a frente.

export type Angles = { number }

export type Pose = {
	-- Pelo nome da peça do R15 que a junta move.
	Joints: { [string]: Angles },
	-- Quanto os pés saem do chão neste instante.
	Lift: number,
}

export type ActName = "Shot" | "Pull" | "Captured" | "Perfect" | "Escaped"

export type ActConfig = {
	Acts: { Shot: number, Captured: number, Perfect: number, Escaped: number },
	RecoilSeconds: number,
	ActOutSeconds: number,
	PullMaxSeconds: number,
}

export type Config = {
	WalkStride: number,
	RunStride: number,
	WalkFrom: number,
	WalkFull: number,
	RunFrom: number,
	RunFull: number,
}

type Point = { number }

local HunterMoves = {}

local function wave(phase: number, shift: number?): number
	return math.sin((phase + (shift or 0)) * 2 * math.pi)
end

local function bump(phase: number, shift: number?): number
	return math.max(0, wave(phase, shift))
end

local function legs(
	joints: { [string]: Angles },
	phase: number,
	swing: number,
	bend: number,
	baseHip: number,
	baseKnee: number,
	spread: number
)
	for index, side in { "Right", "Left" } do
		local shift = if index == 1 then 0 else 0.5
		local hip = baseHip + swing * wave(phase, shift)
		-- O joelho dobra enquanto a perna vem para a frente.
		local knee = baseKnee - bend * bump(phase, shift + 0.22) - 6
		joints[side .. "UpperLeg"] = { hip, 0, if index == 1 then spread else -spread }
		joints[side .. "LowerLeg"] = { knee, 0, 0 }
		-- O pé tenta ficar plano.
		joints[side .. "Foot"] = { -(hip + knee) * 0.75, 0, 0 }
	end
end

local function arm(
	joints: { [string]: Angles },
	side: string,
	pitch: number,
	elbow: number,
	out: number,
	yaw: number?,
	wrist: number?
)
	local sign = if side == "Right" then 1 else -1
	joints[side .. "UpperArm"] = { pitch, (yaw or 0) * sign, out * sign }
	joints[side .. "LowerArm"] = { elbow, 0, 0 }
	joints[side .. "Hand"] = { wrist or 0, 0, 0 }
end

-- Braço da ferramenta: o punho compensa o resto para o cano ficar quase nivelado.
local function toolArm(joints: { [string]: Angles }, pitch: number, elbow: number, lean: number, out: number)
	arm(joints, "Right", pitch, elbow, out, 0, -(pitch + elbow + lean))
end

-- Parado: curvado, vira a cabeça de repente e tamborila os dedos no ar. `armed` = com a
-- ferramenta na mão.
function HunterMoves.Idle(time: number, armed: boolean): Pose
	local joints: { [string]: Angles } = {}
	local twitch = math.max(0, wave(time / 2)) ^ 6
	local look = wave(time / 3.2)
	local lean = -20
	joints.LowerTorso = { 0, 0, 2 * wave(time / 2.4) }
	joints.UpperTorso = { lean + 2 * wave(time / 0.9), 5 * wave(time / 2.4), 0 }
	joints.Head = { 24 - 8 * twitch, 38 * math.sign(look) * math.abs(look) ^ 0.35, 14 * twitch }
	if armed then
		toolArm(joints, 24, 66, lean, 8)
	else
		arm(joints, "Right", 16, 28 + 4 * wave(time / 1.8), 10)
	end
	arm(
		joints,
		"Left",
		42 + 5 * wave(time / 0.35),
		86 + 9 * wave(time / 0.27),
		6,
		-22,
		20 * wave(time / 0.22)
	)
	legs(joints, 0, 0, 0, 2, 2, 2)
	return { Joints = joints, Lift = 0 }
end

-- Andar: passos com pulinho e braço solto. `phase` de 0 a 1 é um ciclo.
function HunterMoves.Walk(phase: number, armed: boolean): Pose
	local joints: { [string]: Angles } = {}
	local lean = -6
	joints.LowerTorso = { 0, 9 * wave(phase), 4 * wave(phase) }
	joints.UpperTorso = { lean + 3 * wave(phase * 2, 0.1), -16 * wave(phase), -3 * wave(phase) }
	joints.Head = { 5 + 5 * wave(phase * 2, 0.2), 8 * wave(phase), 6 * wave(phase, 0.1) }
	if armed then
		toolArm(joints, 10 - 14 * wave(phase), 50, lean, 12)
	else
		arm(joints, "Right", 45 * wave(phase, 0.5), 28 + 20 * bump(phase, 0.5), 14)
	end
	arm(joints, "Left", 45 * wave(phase), 28 + 20 * bump(phase), 14)
	legs(joints, phase, 34, 50, 0, 3, 1)
	return { Joints = joints, Lift = 0.38 * math.abs(wave(phase)) }
end

-- Correr: bem inclinado, passadas grandes.
function HunterMoves.Run(phase: number, armed: boolean): Pose
	local joints: { [string]: Angles } = {}
	local lean = -22
	joints.LowerTorso = { -6, 12 * wave(phase), 3 * wave(phase) }
	joints.UpperTorso = { lean + 5 * wave(phase * 2), -22 * wave(phase), 0 }
	joints.Head = { 18, 10 * wave(phase), 4 * wave(phase) }
	if armed then
		toolArm(joints, 18 - 34 * wave(phase), 62, lean - 6, 16)
	else
		arm(joints, "Right", 10 + 78 * wave(phase, 0.5), 80 + 15 * wave(phase, 0.5), 16)
	end
	arm(joints, "Left", 10 + 78 * wave(phase), 80 + 15 * wave(phase), 16)
	legs(joints, phase, 52, 92, 6, 2, 0)
	return { Joints = joints, Lift = 0.7 * math.abs(wave(phase)) }
end

function HunterMoves.Mix(from: Pose, to: Pose, alpha: number): Pose
	local joints: { [string]: Angles } = {}
	for name, a in from.Joints do
		local b = to.Joints[name]
		joints[name] = {
			a[1] + (b[1] - a[1]) * alpha,
			a[2] + (b[2] - a[2]) * alpha,
			a[3] + (b[3] - a[3]) * alpha,
		}
	end
	return { Joints = joints, Lift = from.Lift + (to.Lift - from.Lift) * alpha }
end

local function ramp(value: number, from: number, full: number): number
	return math.clamp((value - from) / (full - from), 0, 1)
end

-- Quanto de andar (sobre o parado) e de correr (sobre o andar) nesta velocidade.
function HunterMoves.Weights(config: Config, speed: number): (number, number)
	return ramp(speed, config.WalkFrom, config.WalkFull), ramp(speed, config.RunFrom, config.RunFull)
end

-- Avança o ciclo pela distância percorrida em `delta` segundos.
function HunterMoves.Advance(config: Config, phase: number, speed: number, delta: number): number
	local _, run = HunterMoves.Weights(config, speed)
	local stride = config.WalkStride + (config.RunStride - config.WalkStride) * run
	return (phase + speed * delta / stride) % 1
end

-- Um pé encostou no chão entre as duas fases (uma vez em cada meio ciclo).
function HunterMoves.Stepped(before: number, after: number): boolean
	return math.floor((before + 0.25) % 1 * 2) ~= math.floor((after + 0.25) % 1 * 2)
end

function HunterMoves.Sample(config: Config, speed: number, phase: number, time: number, armed: boolean): Pose
	local walk, run = HunterMoves.Weights(config, speed)
	local pose = HunterMoves.Idle(time, armed)
	if walk > 0 then
		local moving = HunterMoves.Walk(phase, armed)
		if run > 0 then
			moving = HunterMoves.Mix(moving, HunterMoves.Run(phase, armed), run)
		end
		pose = HunterMoves.Mix(pose, moving, walk)
	end
	return pose
end

local function copy(pose: Pose): Pose
	local joints: { [string]: Angles } = {}
	for name, angles in pose.Joints do
		joints[name] = { angles[1], angles[2], angles[3] }
	end
	return { Joints = joints, Lift = pose.Lift }
end

-- Soma graus a uma junta.
local function nudge(pose: Pose, name: string, x: number, y: number?, z: number?)
	local angles = pose.Joints[name]
	angles[1] += x
	angles[2] += y or 0
	angles[3] += z or 0
end

local UPPER = { "UpperTorso", "Head" }
local ARMS = {
	"RightUpperArm",
	"RightLowerArm",
	"RightHand",
	"LeftUpperArm",
	"LeftLowerArm",
	"LeftHand",
}
local LEGS = {
	"RightUpperLeg",
	"RightLowerLeg",
	"RightFoot",
	"LeftUpperLeg",
	"LeftLowerLeg",
	"LeftFoot",
}

local function take(pose: Pose, from: { [string]: Angles }, names: { string })
	for _, name in names do
		pose.Joints[name] = from[name]
	end
end

-- Com o jogador parado, as pernas entram na pose; andando, continuam as do passo.
local function brace(pose: Pose, joints: { [string]: Angles }, lift: number, still: number)
	for _, name in LEGS do
		local a, b = pose.Joints[name], joints[name]
		pose.Joints[name] = {
			a[1] + (b[1] - a[1]) * still,
			a[2] + (b[2] - a[2]) * still,
			a[3] + (b[3] - a[3]) * still,
		}
	end
	pose.Lift += (lift - pose.Lift) * still
end

local function leg(joints: { [string]: Angles }, side: string, hip: number, knee: number, out: number)
	joints[side .. "UpperLeg"] = { hip, 0, out }
	joints[side .. "LowerLeg"] = { knee, 0, 0 }
	joints[side .. "Foot"] = { -(hip + knee) * 0.75, 0, 0 }
end

-- Puxão: as duas mãos na ferramenta, corpo para trás e uma perna de cada lado.
local function pull(base: Pose, elapsed: number, still: number, jerk: boolean): Pose
	local pose = copy(base)
	local joints: { [string]: Angles } = {}
	local lean = 12 + 4 * wave(elapsed / 0.8)
	joints.UpperTorso = { lean, -27, 0 }
	joints.Head = { -8, 31, 0 }
	arm(joints, "Right", 70, 20, -35, 0, -(90 + lean))
	arm(joints, "Left", 81, 0, -30)
	take(pose, joints, UPPER)
	take(pose, joints, ARMS)
	leg(joints, "Left", 28, -30, -4)
	leg(joints, "Right", -20, -14, 6)
	brace(pose, joints, 0, still)
	if jerk then
		local shake = math.sin(elapsed * 47)
		local roll = math.sin(elapsed * 59)
		nudge(pose, "UpperTorso", 5 * shake, 0, 6 * roll)
		nudge(pose, "Head", -4 * shake, 0, -5 * roll)
		nudge(pose, "RightUpperArm", 9 * shake)
		nudge(pose, "LeftUpperArm", 9 * shake)
		nudge(pose, "RightHand", -6 * shake, 8 * roll)
	end
	return pose
end

-- Comemoração: a ferramenta para o alto e pulinhos; na perfeita, os dois braços e mais alto.
local function celebrate(base: Pose, elapsed: number, still: number, perfect: boolean): Pose
	local pose = copy(base)
	local joints: { [string]: Angles } = {}
	local beat = elapsed / 0.7
	local sway = wave(beat)
	joints.UpperTorso = { 8, 6 * sway, 6 * sway }
	joints.Head = { 18, 0, 9 * sway }
	arm(joints, "Right", 162 + 12 * wave(elapsed / 0.35), 14, 16, 0, -70)
	if perfect then
		arm(joints, "Left", 162 - 12 * wave(elapsed / 0.35), 14, 28 + 14 * sway)
	else
		-- Soco no ar.
		arm(joints, "Left", 70 + 45 * bump(elapsed / 0.35), 95, 10)
	end
	take(pose, joints, UPPER)
	take(pose, joints, ARMS)
	local hop = math.abs(wave(beat * 1))
	local crouch = 1 - hop
	leg(joints, "Right", 14 * crouch, -28 * crouch, 4)
	leg(joints, "Left", 14 * crouch, -28 * crouch, -4)
	brace(pose, joints, (if perfect then 1.1 else 0.55) * hop, still)
	return pose
end

-- O alien fugiu: ombros caídos, a ferramenta apontando para o chão e a cabeça dizendo que não.
local function slump(base: Pose, elapsed: number, still: number): Pose
	local pose = copy(base)
	local joints: { [string]: Angles } = {}
	joints.UpperTorso = { -28, 0, 0 }
	joints.Head = { -24, 16 * wave(elapsed / 0.6), 0 }
	arm(joints, "Right", 24, 6, 6, 0, -22)
	arm(joints, "Left", 28, 6, 4)
	take(pose, joints, UPPER)
	take(pose, joints, ARMS)
	leg(joints, "Right", 6, -14, 3)
	leg(joints, "Left", 6, -14, -3)
	brace(pose, joints, 0, still)
	return pose
end

-- Coice: o cano sobe e o tronco vai para trás num tranco.
local function recoil(pose: Pose, amount: number)
	nudge(pose, "UpperTorso", 14 * amount)
	nudge(pose, "Head", -8 * amount)
	nudge(pose, "RightUpperArm", 18 * amount)
	nudge(pose, "RightLowerArm", 9 * amount)
	nudge(pose, "RightHand", 11 * amount)
end

-- A pose de um momento da caçada sobre `base`, `elapsed` segundos depois de começar. `walk` (0 a
-- 1) é o quanto o jogador anda; `jerk`, o tranco do puxão. Momento que já acabou devolve `base`.
function HunterMoves.Act(
	config: ActConfig,
	base: Pose,
	act: ActName,
	elapsed: number,
	walk: number,
	jerk: boolean
): Pose
	local duration = if act == "Pull" then config.PullMaxSeconds else (config.Acts :: any)[act]
	if not duration or elapsed < 0 or elapsed >= duration then
		return base
	end
	local still = 1 - walk
	local pose: Pose
	if act == "Shot" then
		pose = copy(base)
	elseif act == "Pull" then
		pose = pull(base, elapsed, still, jerk)
	elseif act == "Escaped" then
		pose = slump(base, elapsed, still)
	else
		pose = celebrate(base, elapsed, still, act == "Perfect")
	end
	if (act == "Shot" or act == "Pull") and elapsed < config.RecoilSeconds then
		local part = elapsed / config.RecoilSeconds
		-- Sobe de uma vez e volta devagar.
		local amount = if part < 0.18 then part / 0.18 else (1 - (part - 0.18) / 0.82) ^ 2
		recoil(pose, amount)
	end
	local out = math.clamp((duration - elapsed) / config.ActOutSeconds, 0, 1)
	if act ~= "Shot" and out < 1 then
		return HunterMoves.Mix(base, pose, out)
	end
	return pose
end

-- Pernas do boneco de referência: junta no pai (de cima para baixo) e a caixa do pé.
local HIP: Point = { 0.5, 0, 0 }
local KNEE: Point = { 0, -1.12, 0 }
local ANKLE: Point = { 0, -1.1, 0 }
local ROOT: Point = { 0, 2.5, 0 }
local FOOT_CENTER: Point = { 0, -0.14, -0.18 }
local FOOT_HALF: Point = { 0.41, 0.15, 0.575 }

-- Gira como CFrame.Angles (X * Y * Z aplicado ao ponto) e desloca até a junta.
local function through(point: Point, angles: Angles?, joint: Point): Point
	local x, y, z = point[1], point[2], point[3]
	if angles then
		local a, b, c = math.rad(angles[1]), math.rad(angles[2]), math.rad(angles[3])
		x, y = x * math.cos(c) - y * math.sin(c), x * math.sin(c) + y * math.cos(c)
		x, z = x * math.cos(b) + z * math.sin(b), -x * math.sin(b) + z * math.cos(b)
		y, z = y * math.cos(a) - z * math.sin(a), y * math.sin(a) + z * math.cos(a)
	end
	return { x + joint[1], y + joint[2], z + joint[3] }
end

-- Altura do ponto mais baixo dos pés do boneco de referência nesta pose.
function HunterMoves.Sole(joints: { [string]: Angles }): number
	local low = math.huge
	for index, side in { "Right", "Left" } do
		local hip = { if index == 1 then HIP[1] else -HIP[1], HIP[2], HIP[3] }
		for _, dx in { -1, 1 } do
			for _, dy in { -1, 1 } do
				for _, dz in { -1, 1 } do
					local point: Point = {
						FOOT_CENTER[1] + dx * FOOT_HALF[1],
						FOOT_CENTER[2] + dy * FOOT_HALF[2],
						FOOT_CENTER[3] + dz * FOOT_HALF[3],
					}
					point = through(point, joints[side .. "Foot"], ANKLE)
					point = through(point, joints[side .. "LowerLeg"], KNEE)
					point = through(point, joints[side .. "UpperLeg"], hip)
					point = through(point, joints.LowerTorso, ROOT)
					low = math.min(low, point[2])
				end
			end
		end
	end
	return low
end

local REST = HunterMoves.Sole({})

-- Quanto subir ou descer o quadril para o pé de apoio ficar no chão (mais o pulinho).
function HunterMoves.Offset(pose: Pose): number
	return pose.Lift + REST - HunterMoves.Sole(pose.Joints)
end

return HunterMoves
