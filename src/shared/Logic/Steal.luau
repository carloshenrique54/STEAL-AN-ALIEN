--!strict
-- Regras puras do roubo (testáveis no Lune): quem pode roubar de quem, e a fiscalização de
-- quem carrega. O servidor monta os dados; aqui só se decide.

-- Por que o roubo é recusado, na ordem em que as regras são conferidas.
export type Block =
	"OwnLab"
	| "Stunned"
	| "Pulling"
	| "Carrying"
	| "NoFreeChamber"
	| "ThiefNovice"
	| "VictimNovice"
	| "VictimInMenu"
	| "DoorLocked"
	| "Sealed"
	| "Experiment"
	| "Taken"
	| "VictimCooldown"
	| "Predator"

export type Attempt = {
	OwnLab: boolean,
	ThiefStunned: boolean,
	ThiefPulling: boolean,
	ThiefCarrying: boolean,
	ThiefFreeChambers: number,
	-- Segundos de jogo acumulados (proteção de novato).
	ThiefPlaytime: number,
	VictimPlaytime: number,
	-- Segundos que restam de proteção de quem ainda está no menu.
	VictimMenuSeconds: number,
	DoorLocked: boolean,
	Sealed: boolean,
	InExperiment: boolean,
	-- Outro ladrão já está com este alien.
	BeingStolen: boolean,
	-- Quando este ladrão roubou esta vítima com sucesso pela última vez (mesmo relógio de Now).
	LastSuccessAt: number?,
	Now: number,
	-- Valor total de base dos aliens de cada um.
	ThiefValue: number,
	VictimValue: number,
}

export type Rules = {
	NoviceSeconds: number,
	VictimCooldownSeconds: number,
	PredatorRatio: number,
}

local Steal = {}

function Steal.NoviceRemaining(playtime: number, noviceSeconds: number): number
	return math.max(0, noviceSeconds - playtime)
end

function Steal.CooldownRemaining(lastAt: number?, now: number, cooldown: number): number
	return if lastAt then math.max(0, lastAt + cooldown - now) else 0
end

-- Anti-predador: o fraco pode roubar o forte; o contrário não.
function Steal.IsPredator(thiefValue: number, victimValue: number, ratio: number): boolean
	return thiefValue > victimValue * ratio
end

-- Devolve nil se pode roubar; senão o motivo e, quando faz sentido, quantos segundos faltam.
function Steal.Check(attempt: Attempt, rules: Rules): (Block?, number?)
	if attempt.OwnLab then
		return "OwnLab", nil
	end
	if attempt.ThiefStunned then
		return "Stunned", nil
	end
	if attempt.ThiefPulling then
		return "Pulling", nil
	end
	if attempt.ThiefCarrying then
		return "Carrying", nil
	end
	if attempt.ThiefFreeChambers < 1 then
		return "NoFreeChamber", nil
	end
	local thiefNovice = Steal.NoviceRemaining(attempt.ThiefPlaytime, rules.NoviceSeconds)
	if thiefNovice > 0 then
		return "ThiefNovice", thiefNovice
	end
	local victimNovice = Steal.NoviceRemaining(attempt.VictimPlaytime, rules.NoviceSeconds)
	if victimNovice > 0 then
		return "VictimNovice", victimNovice
	end
	if attempt.VictimMenuSeconds > 0 then
		return "VictimInMenu", attempt.VictimMenuSeconds
	end
	if attempt.DoorLocked then
		return "DoorLocked", nil
	end
	if attempt.Sealed then
		return "Sealed", nil
	end
	if attempt.InExperiment then
		return "Experiment", nil
	end
	if attempt.BeingStolen then
		return "Taken", nil
	end
	local cooldown = Steal.CooldownRemaining(attempt.LastSuccessAt, attempt.Now, rules.VictimCooldownSeconds)
	if cooldown > 0 then
		return "VictimCooldown", cooldown
	end
	if Steal.IsPredator(attempt.ThiefValue, attempt.VictimValue, rules.PredatorRatio) then
		return "Predator", nil
	end
	return nil, nil
end

-- `untilTime` é o atributo StunnedUntil do Player (pode não existir).
function Steal.IsStunned(untilTime: unknown, now: number): boolean
	return type(untilTime) == "number" and now < untilTime
end

function Steal.CarrySpeed(walkSpeed: number, slowFraction: number): number
	return walkSpeed * (1 - slowFraction)
end

-- Andou mais, no plano, do que daria para andar carregando (com folga para a rede)?
function Steal.TooFast(
	distance: number,
	seconds: number,
	speed: number,
	tolerance: number,
	slack: number
): boolean
	return distance > speed * seconds * tolerance + slack
end

return Steal
