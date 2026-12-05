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

local function idle(id: string, time: number): Pose
	local result = pose()
	local joints = result.Joints
	if id == "Sucateiro" then
		-- Martela o balcão e, de tempos em tempos, coça o capacete.
		local scratching = time % 9 > 6.5
		local strike = math.abs(wave(time, 1.3)) ^ 3
		arm(joints, "Right", 40 + 35 * strike, 35 + 40 * strike, 6, -20)
		if scratching then
			arm(joints, "Left", 135, 105 + 12 * wave(time, 0.22), 22)
		else
			arm(joints, "Left", 38, 30, 4)
		end
		joints.UpperTorso = { -12 + 3 * strike, 0, 0 }
		joints.Head = { -12, 0, if scratching then 12 else 0 }
	elseif id == "Cometa" then
		-- Balança no ritmo e arruma os óculos.
		local fixing = time % 7 > 5.6
		local sway = wave(time, 2.2)
		joints.UpperTorso = { 0, 6 * sway, 7 * sway }
		joints.Head = { 4, 0, -9 * sway }
		arm(joints, "Left", 12, 70, 28 + 6 * sway)
		if fixing then
			arm(joints, "Right", 88, 112, -8)
		else
			arm(joints, "Right", 12, 70, 28 - 6 * sway)
		end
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

local function rest(): Angles
	return { 0, 0, 0 }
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

-- A pose do mercador: o parado dele e, por cima, o momento em curso.
function NpcMoves.Merchant(id: string, time: number, moment: Moment?, fade: number): Pose
	local base = idle(id, time)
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
