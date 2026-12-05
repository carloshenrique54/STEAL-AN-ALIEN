--!strict
-- Animação dos aliens feita por código: o corpo respira, pula e achata; cada peça balança conforme
-- o tipo e a família. Puro: recebe o tempo e devolve deslocamentos em unidades do raio e graus.

-- Parado, andando solto ou se debatendo (arpoado, no tubo ou nas costas de um ladrão).
export type Mood = "Idle" | "Move" | "Struggle"

export type Body = {
	-- Multiplicadores do tamanho do corpo (achatar e esticar) e quanto ele sobe.
	ScaleX: number,
	ScaleY: number,
	ScaleZ: number,
	Rise: number,
}

export type Joint = {
	X: number,
	Y: number,
	Z: number,
	Pitch: number,
	Yaw: number,
	Roll: number,
}

local FLYING = { Floater = true, Ghost = true }

local BLINK_EVERY = 3.7
local BLINK_SECONDS = 0.14
-- Parado, de tempos em tempos o alien dá um pulinho.
local HOP_EVERY = 6.5
local HOP_SECONDS = 0.55

local AlienAnimation = {}

local function squash(amount: number, rise: number): Body
	-- Achatar alarga: o volume quase não muda.
	return { ScaleX = 1 - amount * 0.5, ScaleY = 1 + amount, ScaleZ = 1 - amount * 0.5, Rise = rise }
end

-- Dorminhocos (corpo com olhos fechados): com este barulho no minigame "Não acorde", acordam.
local WAKE_NOISE = 0.85

-- `noise` (0 a 1) só existe para quem está puxando; os outros veem o alien arpoado ainda dormindo.
-- Fora do Arpão, quem se debate (no tubo ou carregado) está acordado.
function AlienAnimation.Awake(mood: Mood, harpooned: boolean, noise: number?): boolean
	if noise then
		return noise >= WAKE_NOISE
	end
	return mood == "Struggle" and not harpooned
end

export type Bubble = { Scale: number, Shake: number }

-- A bolha do nariz: enche e esvazia com a respiração; com barulho, incha e treme até estourar.
function AlienAnimation.Bubble(time: number, harpooned: boolean, noise: number?): Bubble
	if noise then
		return { Scale = 0.95 + noise * 0.65, Shake = math.sin(time * 41) * noise * 0.07 }
	end
	local breath = 0.82 + 0.28 * (0.5 + 0.5 * math.sin(time * 1.7))
	return { Scale = breath, Shake = if harpooned then math.sin(time * 33) * 0.025 else 0 }
end

function AlienAnimation.Body(family: string, mood: Mood, time: number): Body
	if mood == "Struggle" then
		return squash(math.sin(time * 17) * 0.12, math.abs(math.sin(time * 9)) * 0.1)
	end
	if FLYING[family] then
		local speed = if mood == "Move" then 4.2 else 2.1
		return squash(math.sin(time * speed) * 0.03, 0.1 + math.sin(time * speed) * 0.12)
	end
	if mood == "Move" then
		if family == "Blob" then
			local hop = math.abs(math.sin(time * 7))
			return squash((hop - 0.5) * 0.28, hop * 0.35)
		elseif family == "Tentacle" then
			return squash(math.sin(time * 9) * 0.1, math.abs(math.sin(time * 4.5)) * 0.14)
		end
		local step = if family == "Brute" then 7 elseif family == "Biped" then 11 else 15
		local bob = math.abs(math.sin(time * step))
		return squash((bob - 0.5) * 0.08, bob * 0.12)
	end
	local phase = time % HOP_EVERY
	if phase < HOP_SECONDS then
		local part = phase / HOP_SECONDS
		local air = math.sin(part * math.pi)
		return squash(air * 0.22 - math.sin(part * math.pi * 3) * 0.08, air * 0.3)
	end
	return squash(math.sin(time * 2.3) * (if family == "Blob" then 0.065 else 0.035), 0)
end

-- Quanto o olho está aberto (1) ou fechado (perto de 0).
function AlienAnimation.EyeOpen(mood: Mood, time: number): number
	if mood == "Struggle" then
		return 1.2
	end
	local phase = time % BLINK_EVERY
	return if phase < BLINK_SECONDS then 0.12 else 1
end

local function joint(): Joint
	return { X = 0, Y = 0, Z = 0, Pitch = 0, Yaw = 0, Roll = 0 }
end

function AlienAnimation.Joint(
	family: string,
	kind: string,
	index: number,
	side: number,
	mood: Mood,
	time: number
): Joint
	local result = joint()
	local struggling = mood == "Struggle"
	local moving = mood == "Move"
	if kind == "Leg" or kind == "Foot" then
		-- Pernas alternadas: quadrúpede em diagonal, inseto em tripés.
		local group = if family == "Beast"
			then (if index == 1 or index == 4 then 0 else 1)
			elseif family == "Bug" then index % 4 // 2
			else index % 2
		local offset = group * math.pi
		if struggling then
			result.Pitch = math.sin(time * 21 + index * 1.7) * 42
		elseif moving then
			local speed = if family == "Brute" then 7 elseif family == "Biped" then 11 else 15
			result.Pitch = math.sin(time * speed + offset) * (if family == "Bug" then 24 else 36)
		end
	elseif kind == "Arm" then
		if family == "Ghost" then
			result.Y = math.sin(time * 2.6 + side) * 0.14
			result.X = if struggling then math.sin(time * 19 + side * 2) * 0.25 else 0
		elseif struggling then
			result.Roll = side * (65 + math.sin(time * 18 + side) * 55)
		elseif moving then
			result.Pitch = math.sin(time * (if family == "Brute" then 7 else 11)) * 38 * side
		else
			result.Roll = side * (3 + math.sin(time * 2.3) * 4)
		end
	elseif kind == "Tentacle" then
		local speed = if struggling then 15 elseif moving then 9 else 2.4
		local reach = if struggling then 30 elseif moving then 22 else 9
		result.Pitch = math.sin(time * speed + index * 1.1) * reach
		result.Roll = math.cos(time * speed + index * 1.7) * reach * 0.7
	elseif kind == "Antenna" then
		local speed = if struggling then 16 elseif moving then 8 else 2
		local reach = if struggling then 18 elseif moving then 12 else 6
		result.Pitch = math.sin(time * speed + index) * reach
		result.Roll = math.cos(time * speed * 0.8 + index * 2) * reach * 0.6
	elseif kind == "Wing" then
		local speed = if mood == "Idle" then 9 else 38
		result.Roll = side * math.sin(time * speed) * (if mood == "Idle" then 8 else 34)
	elseif kind == "Tail" then
		local speed = if struggling then 15 elseif moving then 9 else 3
		if family == "Ghost" then
			result.X = math.sin(time * speed - index * 1.1) * 0.07 * index
		else
			result.Yaw = math.sin(time * speed) * (if struggling then 45 else 25)
		end
	elseif kind == "Orbit" then
		local speed = if struggling then 300 elseif moving then 140 else 65
		result.Yaw = (time * speed) % 360
		result.Y = math.sin(time * 3 + index * 1.3) * 0.08
	elseif kind == "Mouth" then
		if struggling then
			result.Y = -math.abs(math.sin(time * 12)) * 0.06
		end
	end
	return result
end

return AlienAnimation
