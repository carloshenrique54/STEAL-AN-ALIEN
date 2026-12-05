--!strict
-- Poses dos mercadores e dos soldados (puro). Mesma convenção de Logic/HunterMoves: {x, y, z} em
-- graus; ombro e quadril positivos vão para a frente, joelho negativo dobra, tronco negativo
-- inclina para a frente.

export type Angles = { number }

export type Pose = {
	-- Só as juntas que o gesto toma; as outras ficam com o parado do Roblox.
	Joints: { [string]: Angles },
	-- Corpo inteiro: quanto sai do chão e quantos graus gira.
	Lift: number,
	Spin: number,
}

local NpcMoves = {}

local function wave(time: number, period: number, shift: number?): number
	return math.sin((time / period + (shift or 0)) * 2 * math.pi)
end

local function pose(): Pose
	return { Joints = {}, Lift = 0, Spin = 0 }
end

-- `out` positivo afasta o braço do corpo.
local function arm(
	joints: { [string]: Angles },
	side: string,
	pitch: number,
	elbow: number,
	out: number,
	wrist: number?
)
	local sign = if side == "Right" then 1 else -1
	joints[side .. "UpperArm"] = { pitch, 0, out * sign }
	joints[side .. "LowerArm"] = { elbow, 0, 0 }
	joints[side .. "Hand"] = { wrist or 0, 0, 0 }
end

local function smooth(value: number): number
	local part = math.clamp(value, 0, 1)
	return part * part * (3 - 2 * part)
end

-- Quanto aparece (0 a 1) um trecho que, em cada ciclo, vai de `from` até o fim: entra e sai em
-- `fade` segundos, sem salto.
local function window(time: number, period: number, from: number, fade: number): number
	local part = time % period
	return smooth((part - from) / fade) * smooth((period - part) / fade)
end

local function between(a: number, b: number, alpha: number): number
	return a + (b - a) * alpha
end

local function idle(id: string, time: number): Pose
	local result = pose()
	local joints = result.Joints
	if id == "Sucateiro" then
		-- Apoiado no balcão e, de tempos em tempos, coça o capacete.
		local scratching = window(time, 9, 6.3, 0.55)
		local breath = wave(time, 2.6)
		arm(joints, "Right", 38 + 3 * breath, 34, 8, -10)
		arm(
			joints,
			"Left",
			between(38 - 3 * breath, 135, scratching),
			between(34, 105 + 12 * wave(time, 0.3), scratching),
			between(8, 22, scratching)
		)
		joints.UpperTorso = { -12 + 2 * breath, 0, 0 }
		joints.Head = { 4, 10 * wave(time, 7), 12 * scratching }
	elseif id == "Cometa" then
		-- Balança no ritmo e arruma os óculos.
		local fixing = window(time, 7, 5.3, 0.5)
		local sway = wave(time, 2.2)
		joints.UpperTorso = { 0, 6 * sway, 7 * sway }
		joints.Head = { 4, 0, -9 * sway }
		arm(joints, "Left", 12, 70, 28 + 6 * sway)
		arm(
			joints,
			"Right",
			between(12, 88, fixing),
			between(70, 112, fixing),
			between(28 - 6 * sway, -8, fixing)
		)
	elseif id == "Colecionador" then
		-- Mãos para trás, olhando devagar para os lados.
		arm(joints, "Right", -34, 18, -6)
		arm(joints, "Left", -34, 18, -6)
		joints.UpperTorso = { 2, 8 * wave(time, 8), 0 }
		joints.Head = { 6, 34 * wave(time, 8, 0.08), 0 }
	else
		-- Flutua de braços abertos.
		local float = wave(time, 3)
		arm(joints, "Right", 20 + 8 * float, 30, 48 + 8 * float)
		arm(joints, "Left", 20 + 8 * float, 30, 48 + 8 * float)
		joints.Head = { 6, 0, 8 * wave(time, 4) }
		result.Lift = 0.45 + 0.3 * float
	end
	return result
end

local function greet(id: string, time: number): Pose
	local result = pose()
	local joints = result.Joints
	if id == "Sucateiro" then
		arm(joints, "Right", 165, 20 + 35 * wave(time, 0.55), 28)
		joints.UpperTorso = { 4, 0, -5 }
		joints.Head = { 8, 0, 8 }
	elseif id == "Cometa" then
		local swing = wave(time, 0.45)
		arm(joints, "Right", 155, 28 + 22 * swing, 34 + 10 * swing)
		arm(joints, "Left", 155, 28 - 22 * swing, 34 - 10 * swing)
		joints.Head = { 10, 0, 10 * swing }
	elseif id == "Colecionador" then
		-- Reverência com a mão no peito.
		arm(joints, "Right", 38, 100, -22)
		arm(joints, "Left", -40, 20, -6)
		joints.UpperTorso = { -34, 0, 0 }
		joints.Head = { -14, 0, 0 }
		result.Lift = 0
	else
		arm(joints, "Right", 100, 85, 40, 20 * wave(time, 0.3))
		arm(joints, "Left", 20, 30, 45)
		joints.Head = { 6, 0, 18 * wave(time, 0.9) }
		result.Lift = 0.7
	end
	return result
end

-- `part` vai de 0 a 1 ao longo da comemoração.
local function deal(id: string, time: number, part: number): Pose
	local result = pose()
	local joints = result.Joints
	local turn = part * part * (3 - 2 * part) * 360
	if id == "Sucateiro" then
		local pump = math.abs(wave(time, 0.5))
		arm(joints, "Right", 80 + 25 * pump, 75, 16, -40)
		arm(joints, "Left", 80 + 25 * pump, 75, 16, -40)
		joints.UpperTorso = { 6, 0, 0 }
		joints.Head = { 14, 0, 0 }
		result.Lift = 0.25 * pump
	elseif id == "Cometa" then
		arm(joints, "Right", 140, 20, 55)
		arm(joints, "Left", 140, 20, 55)
		joints.Head = { 14, 0, 0 }
		result.Spin = turn
		result.Lift = 0.7 * math.sin(part * math.pi)
	elseif id == "Colecionador" then
		local rub = wave(time, 0.32)
		arm(joints, "Right", 42 + 9 * rub, 78, -20)
		arm(joints, "Left", 42 - 9 * rub, 78, -20)
		joints.UpperTorso = { -16, 0, 0 }
		joints.Head = { -2, 0, 6 * wave(time, 1.2) }
	else
		arm(joints, "Right", 150, 10, 40)
		arm(joints, "Left", 150, 10, 40)
		joints.Head = { 18, 0, 0 }
		result.Spin = turn * 2
		result.Lift = 0.5 + 2 * math.sin(part * math.pi)
	end
	return result
end

local function bump(time: number, period: number, shift: number?): number
	return math.abs(wave(time, period, shift))
end

-- Quanto o martelo está erguido (0 a 1): sobe devagar e desce de uma vez.
local function hammer(time: number, period: number, strike: number): number
	local part = (time / period) % 1
	local drop = strike - 0.12
	if part < drop then
		local up = part / drop
		return up * up * (3 - 2 * up)
	elseif part < strike then
		return 1 - (part - drop) / 0.12
	end
	-- Quica na bigorna em vez de ficar parado nela.
	return 0.2 * math.sin((part - strike) / (1 - strike) * math.pi)
end

NpcMoves.HammerPeriod = 0.9
NpcMoves.HammerStrike = 0.75

-- A batida aconteceu entre os dois instantes?
function NpcMoves.Struck(before: number, after: number): boolean
	local period, strike = NpcMoves.HammerPeriod, NpcMoves.HammerStrike
	return math.floor(after / period - strike) > math.floor(before / period - strike)
end

local activities: { [string]: (time: number, result: Pose) -> () } = {
	Hammer = function(time, result)
		local up = hammer(time, NpcMoves.HammerPeriod, NpcMoves.HammerStrike)
		arm(result.Joints, "Right", 40 + 70 * up, 30 + 60 * up, 8)
		arm(result.Joints, "Left", 45, 35, -6)
		result.Joints.UpperTorso = { -16 + 14 * up, -8 * up, 0 }
		result.Joints.Head = { -16 + 6 * up, 0, 0 }
	end,
	Tinker = function(time, result)
		arm(result.Joints, "Right", 55 + 4 * wave(time, 0.8), 40, -6, 30 * wave(time, 0.42))
		arm(result.Joints, "Left", 55, 40, -6)
		result.Joints.UpperTorso = { -18, 4 * wave(time, 2.6), 0 }
		result.Joints.Head = { -20, 0, 7 * wave(time, 3.4) }
	end,
	Sort = function(time, result)
		local reach = wave(time, 1.3)
		arm(result.Joints, "Right", 62 + 26 * reach, 24, 6)
		arm(result.Joints, "Left", 62 - 26 * reach, 24, 6)
		result.Joints.UpperTorso = { -34 + 8 * wave(time, 0.65), 10 * reach, 0 }
		result.Joints.Head = { -14, 8 * reach, 0 }
	end,
	Weigh = function(time, result)
		local heft = wave(time, 2.4)
		arm(result.Joints, "Right", 55 + 18 * heft, 36, -8)
		arm(result.Joints, "Left", 55 + 18 * heft, 36, -8)
		result.Joints.UpperTorso = { -12 + 6 * heft, 0, 0 }
		result.Joints.Head = { -18, 0, 9 * wave(time, 3.1) }
	end,
	Wipe = function(time, result)
		-- Enxuga a testa e sacode a mão.
		arm(result.Joints, "Right", 118, 124, -10 + 12 * wave(time, 0.8))
		arm(result.Joints, "Left", 12, 62, 28)
		result.Joints.UpperTorso = { 6, 0, 3 }
		result.Joints.Head = { 12, 8 * wave(time, 1.6), 0 }
	end,
	Jar = function(time, result)
		-- Sacode o pote e depois olha contra a luz.
		local up = window(time, 4, 2.2, 0.55)
		local shake = wave(time, 0.28) * (1 - up)
		arm(
			result.Joints,
			"Right",
			between(82 + 8 * shake, 132, up),
			between(68 + 12 * wave(time, 0.28, 0.25) * (1 - up), 28, up),
			between(6, 8, up)
		)
		arm(result.Joints, "Left", between(20, 12, up), between(50, 62, up), between(22, 28, up))
		result.Joints.UpperTorso = { 3, 0, 0 }
		result.Joints.Head = { between(-2, 24, up), between(-8, -12, up), 5 * shake }
	end,
	Count = function(time, result)
		arm(result.Joints, "Left", 45, 70, -8)
		arm(result.Joints, "Right", 46 + 9 * bump(time, 0.9), 68, -16)
		result.Joints.UpperTorso = { -8, 0, 0 }
		result.Joints.Head = { -22, 0, 6 * wave(time, 1.8) }
	end,
	Stir = function(time, result)
		local round = wave(time, 1.4)
		arm(result.Joints, "Right", 55 + 13 * round, 35, 10 * wave(time, 1.4, 0.25))
		arm(result.Joints, "Left", 18, 42, 20)
		result.Joints.UpperTorso = { -12, 7 * wave(time, 1.4, 0.25), 0 }
		result.Joints.Head = { -15, 0, 0 }
	end,
	Feed = function(time, result)
		arm(result.Joints, "Right", 82, 30, 2, 24 * bump(time, 0.7))
		arm(result.Joints, "Left", 34, 80, -10)
		result.Joints.UpperTorso = { -10, 0, 0 }
		result.Joints.Head = { -12, 0, 10 * wave(time, 2.8) }
	end,
	Dance = function(time, result)
		local beat = wave(time, 0.9)
		arm(result.Joints, "Right", 118 + 42 * beat, 40, 30)
		arm(result.Joints, "Left", 118 - 42 * beat, 40, 30)
		result.Joints.UpperTorso = { 0, 14 * wave(time, 1.8), 10 * beat }
		result.Joints.Head = { 6, 0, -10 * beat }
		result.Lift = 0.32 * bump(time, 0.9)
	end,
	Inspect = function(time, result)
		local lean = math.max(0, wave(time, 4))
		arm(result.Joints, "Right", 80, 90, -14)
		arm(result.Joints, "Left", -34, 18, -6)
		result.Joints.UpperTorso = { -14 - 10 * lean, 0, 0 }
		result.Joints.Head = { -8, 11 * wave(time, 3), 0 }
	end,
	Polish = function(time, result)
		arm(result.Joints, "Right", 76 + 15 * wave(time, 0.9), 30, 12 * wave(time, 0.9, 0.25))
		arm(result.Joints, "Left", 36, 40, 6)
		result.Joints.UpperTorso = { -10, 5 * wave(time, 0.9), 0 }
		result.Joints.Head = { -5, 0, 0 }
	end,
	Notes = function(time, result)
		local looking = window(time, 5, 3.4, 0.5)
		arm(result.Joints, "Left", 46, 84, -10)
		arm(result.Joints, "Right", 50 + 3 * wave(time, 0.3), 80 + 5 * wave(time, 0.41), -22)
		result.Joints.UpperTorso = { -6, 0, 0 }
		result.Joints.Head = { between(-22, 8, looking), 28 * looking, 0 }
	end,
	Ponder = function(time, result)
		arm(result.Joints, "Right", 50, 125, -18)
		arm(result.Joints, "Left", 20, 80, -30)
		result.Joints.UpperTorso = { 3, 0, 0 }
		result.Joints.Head = { 6, 14 * wave(time, 4.5), 9 }
	end,
	Juggle = function(time, result)
		local toss = wave(time, 0.75)
		arm(result.Joints, "Right", 55 + 13 * toss, 62 - 14 * toss, 10)
		arm(result.Joints, "Left", 55 - 13 * toss, 62 + 14 * toss, 10)
		result.Joints.UpperTorso = { 4, 0, 0 }
		result.Joints.Head = { 14, 9 * toss, 0 }
		result.Lift = 0.45 + 0.15 * wave(time, 3)
	end,
	Charge = function(time, result)
		local buzz = wave(time, 0.5)
		arm(result.Joints, "Right", 80, 22, 6, 12 * buzz)
		arm(result.Joints, "Left", 80, 22, 6, -12 * buzz)
		result.Joints.UpperTorso = { -8, 0, 0 }
		result.Joints.Head = { -8, 0, 4 * buzz }
		result.Lift = 0.6 + 0.18 * wave(time, 1.6)
	end,
	Meditate = function(time, result)
		local float = wave(time, 4)
		for _, side in { "Right", "Left" } do
			arm(result.Joints, side, 40, 70, 40 + 4 * float)
			local sign = if side == "Right" then 1 else -1
			result.Joints[side .. "UpperLeg"] = { 72, 0, 26 * sign }
			result.Joints[side .. "LowerLeg"] = { -104, 0, 0 }
			result.Joints[side .. "Foot"] = { 20, 0, 0 }
		end
		result.Joints.UpperTorso = { 2, 0, 0 }
		result.Joints.Head = { 8, 0, 0 }
		result.Lift = 1.6 + 0.28 * float
	end,
}

NpcMoves.Activities = activities

local function rest(): Angles
	return { 0, 0, 0 }
end

-- Mãos ocupadas carregando uma peça de sucata (vai por cima dos braços do passo).
function NpcMoves.Carry(): { [string]: Angles }
	local joints: { [string]: Angles } = {}
	arm(joints, "Right", 46, 52, -10)
	arm(joints, "Left", 46, 52, -10)
	return joints
end

-- Passa de `from` para `to`; junta que só um dos dois toma vai e volta do descanso.
function NpcMoves.Mix(from: Pose, to: Pose, alpha: number): Pose
	local joints: { [string]: Angles } = {}
	local names: { [string]: boolean } = {}
	for name in from.Joints do
		names[name] = true
	end
	for name in to.Joints do
		names[name] = true
	end
	for name in names do
		local a, b = from.Joints[name] or rest(), to.Joints[name] or rest()
		joints[name] = {
			a[1] + (b[1] - a[1]) * alpha,
			a[2] + (b[2] - a[2]) * alpha,
			a[3] + (b[3] - a[3]) * alpha,
		}
	end
	return {
		Joints = joints,
		Lift = from.Lift + (to.Lift - from.Lift) * alpha,
		Spin = to.Spin,
	}
end

-- Quanto um gesto de `duration` segundos aparece em `elapsed`: entra e sai em `fade`.
function NpcMoves.Envelope(elapsed: number, duration: number, fade: number): number
	if elapsed < 0 or elapsed >= duration then
		return 0
	end
	return math.min(1, elapsed / fade, (duration - elapsed) / fade)
end

export type Moment = { Name: "Greet" | "Deal", Elapsed: number, Duration: number }

-- A pose do mercador: a atividade da rotina (sem ela, ou atendendo, o parado dele) e, por cima, o
-- momento em curso.
function NpcMoves.Merchant(id: string, activity: string?, time: number, moment: Moment?, fade: number): Pose
	local base: Pose
	local act = activity and activities[activity]
	if act then
		base = pose()
		act(time, base)
	else
		base = idle(id, time)
	end
	if not moment then
		return base
	end
	local weight = NpcMoves.Envelope(moment.Elapsed, moment.Duration, fade)
	if weight <= 0 then
		return base
	end
	local top = if moment.Name == "Greet"
		then greet(id, moment.Elapsed)
		else deal(id, moment.Elapsed, math.clamp(moment.Elapsed / moment.Duration, 0, 1))
	return NpcMoves.Mix(base, top, weight)
end

-- Para onde virar tronco e cabeça (graus, positivo à esquerda) para olhar o ponto (x, z) no espaço
-- do NPC, que olha para -Z.
function NpcMoves.Turn(x: number, z: number, torso: number, head: number): (number, number)
	local yaw = math.deg(math.atan2(-x, -z))
	local body = math.clamp(yaw * 0.45, -torso, torso)
	return body, math.clamp(yaw - body, -head, head)
end

-- Agachar (0 a 1): o que somar às pernas.
function NpcMoves.Crouch(amount: number): { [string]: Angles }
	local joints: { [string]: Angles } = {}
	for _, side in { "Right", "Left" } do
		joints[side .. "UpperLeg"] = { 48 * amount, 0, 0 }
		joints[side .. "LowerLeg"] = { -84 * amount, 0, 0 }
		joints[side .. "Foot"] = { 36 * amount, 0, 0 }
	end
	joints.UpperTorso = { -16 * amount, 0, 0 }
	return joints
end

-- Coice (1 no tiro, 0 depois de `duration`): sobe de uma vez e volta devagar.
function NpcMoves.Recoil(elapsed: number, duration: number): number
	if elapsed < 0 or elapsed >= duration then
		return 0
	end
	local part = elapsed / duration
	return if part < 0.18 then part / 0.18 else (1 - (part - 0.18) / 0.82) ^ 2
end

-- Inclinação da mira (graus, positivo para cima) para um alvo `rise` acima e `distance` à frente.
function NpcMoves.Aim(rise: number, distance: number, limit: number): number
	return math.clamp(math.deg(math.atan2(rise, math.max(distance, 0.1))), -limit, limit)
end

return NpcMoves
