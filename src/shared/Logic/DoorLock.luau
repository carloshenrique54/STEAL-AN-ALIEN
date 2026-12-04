--!strict
-- Estado puro da Porta Blindada: a Trava que o dono aperta (com recarga) e o escudo automático
-- de depois de um roubo. Os instantes vêm de quem chama.

export type State = {
	-- Fim da trava apertada pelo dono.
	LockedUntil: number,
	-- Fim do escudo pós-roubo.
	ShieldUntil: number,
	-- A partir de quando o botão pode ser apertado de novo.
	ReadyAt: number,
}

local DoorLock = {}

function DoorLock.new(): State
	return { LockedUntil = 0, ShieldUntil = 0, ReadyAt = 0 }
end

-- Quanto falta para a porta destrancar (0 = destrancada).
function DoorLock.LockedRemaining(state: State, now: number): number
	return math.max(0, math.max(state.LockedUntil, state.ShieldUntil) - now)
end

function DoorLock.IsLocked(state: State, now: number): boolean
	return DoorLock.LockedRemaining(state, now) > 0
end

function DoorLock.CooldownRemaining(state: State, now: number): number
	return math.max(0, state.ReadyAt - now)
end

-- Dono apertou o botão. Devolve nil se trancou; senão "Locked" ou "Cooldown".
function DoorLock.Press(
	state: State,
	now: number,
	seconds: number,
	cooldown: number
): ("Locked" | "Cooldown")?
	if DoorLock.IsLocked(state, now) then
		return "Locked"
	end
	if DoorLock.CooldownRemaining(state, now) > 0 then
		return "Cooldown"
	end
	state.LockedUntil = now + seconds
	state.ReadyAt = state.LockedUntil + cooldown
	return nil
end

-- O escudo não mexe na recarga do botão: quem foi roubado não é punido.
function DoorLock.Shield(state: State, now: number, seconds: number)
	state.ShieldUntil = math.max(state.ShieldUntil, now + seconds)
end

return DoorLock
