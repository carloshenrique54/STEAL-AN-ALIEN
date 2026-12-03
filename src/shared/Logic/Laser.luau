--!strict
-- Ritmo dos lasers do corredor (lógica pura). Servidor e cliente usam o mesmo relógio, então o
-- feixe que o ladrão vê é o que o servidor cobra.

export type Rhythm = { OnSeconds: number, OffSeconds: number }

local Laser = {}

-- Segundos desde o último acendimento do feixe com este atraso.
function Laser.Position(rhythm: Rhythm, phase: number, time: number): number
	return (time - phase) % (rhythm.OnSeconds + rhythm.OffSeconds)
end

function Laser.IsOn(rhythm: Rhythm, phase: number, time: number): boolean
	return Laser.Position(rhythm, phase, time) < rhythm.OnSeconds
end

-- Aceso com folga nas duas pontas: é o que derruba o alien.
function Laser.IsHot(rhythm: Rhythm, phase: number, time: number, grace: number): boolean
	local position = Laser.Position(rhythm, phase, time)
	return position >= grace and position < rhythm.OnSeconds - grace
end

-- Apagado e prestes a acender.
function Laser.IsWarning(rhythm: Rhythm, phase: number, time: number, warn: number): boolean
	local position = Laser.Position(rhythm, phase, time)
	return position >= rhythm.OnSeconds + rhythm.OffSeconds - warn
end

-- O trecho percorrido entre duas medições passou pela faixa do feixe?
function Laser.Crosses(from: number, to: number, at: number, halfThickness: number): boolean
	return math.min(from, to) <= at + halfThickness and math.max(from, to) >= at - halfThickness
end

return Laser
