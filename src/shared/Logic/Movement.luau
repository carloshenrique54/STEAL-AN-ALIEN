--!strict
-- Regras de correr e do fôlego (puro; números em Config/Movement).

export type Config = {
	WalkSpeed: number,
	RunSpeed: number,
	StaminaSeconds: number,
	RecoverSeconds: number,
	RestartFraction: number,
}

export type Flags = { Carrying: boolean, Pulling: boolean, Stunned: boolean }

export type Stamina = {
	-- Segundos de corrida que restam.
	Seconds: number,
	-- Zerou e ainda não recuperou o bastante.
	Exhausted: boolean,
}

local Movement = {}

function Movement.Full(config: Config): Stamina
	return { Seconds = config.StaminaSeconds, Exhausted = false }
end

-- Quem leva um alien roubado, puxa ou está atordoado não corre.
function Movement.CanRun(flags: Flags): boolean
	return not (flags.Carrying or flags.Pulling or flags.Stunned)
end

-- Avança `delta` segundos: devolve o fôlego novo e se o jogador está correndo.
function Movement.Step(
	config: Config,
	stamina: Stamina,
	wants: boolean,
	moving: boolean,
	flags: Flags,
	delta: number
): (Stamina, boolean)
	local running = wants
		and moving
		and Movement.CanRun(flags)
		and not stamina.Exhausted
		and stamina.Seconds > 0
	local seconds = if running
		then stamina.Seconds - delta
		else stamina.Seconds + delta * config.StaminaSeconds / config.RecoverSeconds
	seconds = math.clamp(seconds, 0, config.StaminaSeconds)
	local exhausted = stamina.Exhausted
	if seconds <= 0 then
		exhausted = true
	elseif seconds >= config.StaminaSeconds * config.RestartFraction then
		exhausted = false
	end
	return { Seconds = seconds, Exhausted = exhausted }, running
end

-- Velocidade do personagem; `carrySpeed` é a de quem leva um alien roubado.
function Movement.Speed(config: Config, flags: Flags, running: boolean, carrySpeed: number): number
	if flags.Stunned then
		return 0
	elseif flags.Carrying then
		return carrySpeed
	elseif running and Movement.CanRun(flags) then
		return config.RunSpeed
	end
	return config.WalkSpeed
end

return Movement
