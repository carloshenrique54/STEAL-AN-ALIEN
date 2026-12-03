--!strict
-- Regras puras do Detector (testáveis no Lune).

export type RadarPoint = { X: number, Y: number }

local Detector = {}

function Detector.Range(rangeByLevel: { number }, level: number): number
	return rangeByLevel[math.clamp(math.floor(level), 1, #rangeByLevel)]
end

-- Intervalo entre bipes: lento na borda do alcance, rápido colado no esconderijo.
-- nil se estiver fora do alcance.
function Detector.BeepInterval(distance: number, range: number, slowest: number, fastest: number): number?
	if range <= 0 or distance > range then
		return nil
	end
	local t = math.clamp(distance / range, 0, 1)
	return fastest + (slowest - fastest) * t
end

-- 0 fora do alcance, 1 em cima do esconderijo (usado para tremor e partículas).
function Detector.Intensity(distance: number, range: number): number
	if range <= 0 or distance > range then
		return 0
	end
	return 1 - math.clamp(distance / range, 0, 1)
end

-- Onde um sinal aparece no radar: X para a direita e Y para a frente de quem olha, em frações do
-- raio. dx/dz é o sinal em relação ao jogador; lookX/lookZ, para onde a câmera olha no chão.
-- nil se estiver fora do alcance.
function Detector.RadarPoint(dx: number, dz: number, lookX: number, lookZ: number, range: number): RadarPoint?
	if range <= 0 or dx * dx + dz * dz > range * range then
		return nil
	end
	local length = math.sqrt(lookX * lookX + lookZ * lookZ)
	local fx, fz = 0, -1
	if length > 1e-4 then
		fx, fz = lookX / length, lookZ / length
	end
	return { X = (dz * fx - dx * fz) / range, Y = (dx * fx + dz * fz) / range }
end

-- Brilho do sinal depois que a varredura passa por ele: 1 na hora, quase 0 uma volta depois.
-- sweepAngle em radianos, no sentido horário a partir da frente.
function Detector.SweepGlow(point: RadarPoint, sweepAngle: number): number
	local turn = 2 * math.pi
	local age = (sweepAngle - math.atan2(point.X, point.Y)) % turn
	return 1 - age / turn
end

return Detector
