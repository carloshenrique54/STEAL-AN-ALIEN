--!strict
-- Movimento de fuga dos aliens (testável no Lune). A posição é função só do tempo e de uma
-- semente: o servidor usa para validar o Arpão e cada cliente calcula a mesma coisa para
-- animar, sem replicar posição pela rede.

-- Mesmo formato de Config/Flee (declarado aqui para a lógica seguir pura).
export type Config = {
	RingMargin: number,
	Dorminhoco: { OutsideSeconds: number },
	Corredor: { RunLength: number, RunSpeed: number, ZigWidth: number, ZigSeconds: number },
	Saltador: { HopHeight: number, HopSeconds: number, RestSeconds: number, HopRadius: number },
	Brutamontes: { WanderRadius: number, WanderSpeed: number, KnockdownSeconds: number },
	Teleportador: { TeleportSeconds: number, TeleportRadius: number, VanishSeconds: number },
	Flutuante: {
		CircleRadius: number,
		CircleSpeed: number,
		Height: number,
		RiseSeconds: number,
		ClaimLift: number,
	},
}

export type Motion = {
	Behavior: string,
	Seed: number,
	-- Ponto de saída do esconderijo (HomeY = altura de quem está no chão plano).
	HomeX: number,
	HomeY: number,
	HomeZ: number,
	-- Zona do alien: raio de dentro e de fora na direção do ângulo (os contornos são irregulares).
	Limits: (angle: number) -> (number, number),
	-- Quanto o chão irregular sobe em (x, z): o alien acompanha o relevo.
	Ground: ((x: number, z: number) -> number)?,
	EmergedAt: number,
	-- Instante em que foi arpoado: o alien para onde estava.
	ClaimedAt: number?,
}

local TAU = math.pi * 2

local Flee = {}

-- Número entre 0 e 1 que depende só da semente e do índice.
local function noise(seed: number, index: number): number
	return ((seed * 7919 + index * 104729 + index * index * 389) % 1000) / 1000
end

-- Vai e volta entre -span/2 e span/2, começando em 0 e subindo.
local function triangle(distance: number, span: number): number
	local m = (distance + span / 2) % (2 * span)
	if m > span then
		m = 2 * span - m
	end
	return m - span / 2
end

-- Ponto k de um círculo que passa pela origem (o centro depende da semente).
local function onCircle(seed: number, radius: number, angle: number): (number, number)
	local start = noise(seed, 0) * TAU
	return radius * (math.cos(start + angle) - math.cos(start)),
		radius * (math.sin(start + angle) - math.sin(start))
end

-- Deslocamento em relação ao ponto de saída, `elapsed` segundos depois de sair.
function Flee.Offset(
	config: Config,
	behavior: string,
	seed: number,
	elapsed: number
): (number, number, number)
	local t = math.max(0, elapsed)
	if behavior == "Corredor" then
		local run = config.Corredor
		local heading = noise(seed, 0) * TAU
		local along = triangle(t * run.RunSpeed, run.RunLength)
		local side = triangle(t / run.ZigSeconds * run.ZigWidth * 2, run.ZigWidth)
		local cos, sin = math.cos(heading), math.sin(heading)
		return along * cos - side * sin, 0, along * sin + side * cos
	elseif behavior == "Saltador" then
		local hop = config.Saltador
		local cycle = hop.HopSeconds + hop.RestSeconds
		local index = math.floor(t / cycle)
		local progress = math.min(1, (t - index * cycle) / hop.HopSeconds)
		local fromX, fromZ = onCircle(seed, hop.HopRadius, index * 2.1)
		local toX, toZ = onCircle(seed, hop.HopRadius, (index + 1) * 2.1)
		return fromX + (toX - fromX) * progress,
			4 * hop.HopHeight * progress * (1 - progress),
			fromZ + (toZ - fromZ) * progress
	elseif behavior == "Brutamontes" then
		local brute = config.Brutamontes
		local x, z = onCircle(seed, brute.WanderRadius, t * brute.WanderSpeed)
		return x, 0, z
	elseif behavior == "Teleportador" then
		local blink = config.Teleportador
		local index = math.floor(t / blink.TeleportSeconds)
		if index == 0 then
			return 0, 0, 0
		end
		local angle = noise(seed, index) * TAU
		local radius = blink.TeleportRadius * (0.5 + 0.5 * noise(seed + 1, index))
		return radius * math.cos(angle), 0, radius * math.sin(angle)
	elseif behavior == "Flutuante" then
		local float = config.Flutuante
		local x, z = onCircle(seed, float.CircleRadius, t * float.CircleSpeed)
		return x, float.Height * math.min(1, t / float.RiseSeconds), z
	end
	return 0, 0, 0
end

-- Mantém o ponto dentro do anel [minRadius, maxRadius] em volta do centro do mapa.
function Flee.ClampToRing(x: number, z: number, minRadius: number, maxRadius: number): (number, number)
	local length = math.sqrt(x * x + z * z)
	if length < 1e-6 then
		return minRadius, 0
	end
	local scale = math.clamp(length, minRadius, maxRadius) / length
	return x * scale, z * scale
end

-- Posição do alien no instante `now`.
function Flee.Position(config: Config, motion: Motion, now: number): (number, number, number)
	local claimedAt = motion.ClaimedAt
	local moving = if claimedAt then math.min(now, claimedAt) else now
	local dx, dy, dz = Flee.Offset(config, motion.Behavior, motion.Seed, moving - motion.EmergedAt)
	if claimedAt and motion.Behavior == "Flutuante" then
		local float = config.Flutuante
		dy += float.ClaimLift * math.clamp((now - claimedAt) / float.RiseSeconds, 0, 1)
	end
	local wantX, wantZ = motion.HomeX + dx, motion.HomeZ + dz
	local from, to = motion.Limits(math.atan2(wantZ, wantX))
	local inner = if from > 0 then from + config.RingMargin else 0
	local x, z = Flee.ClampToRing(wantX, wantZ, inner, to - config.RingMargin)
	local ground = motion.Ground
	return x, motion.HomeY + dy + (if ground then ground(x, z) else 0), z
end

-- O Teleportador está sumindo/reaparecendo? (efeito visual)
function Flee.IsVanishing(config: Config, behavior: string, elapsed: number): boolean
	if behavior ~= "Teleportador" then
		return false
	end
	local blink = config.Teleportador
	local phase = elapsed % blink.TeleportSeconds
	return (elapsed >= blink.TeleportSeconds and phase < blink.VanishSeconds)
		or phase > blink.TeleportSeconds - blink.VanishSeconds
end

return Flee
