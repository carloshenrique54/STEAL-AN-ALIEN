--!strict
-- Regras puras do Detector (testáveis no Lune).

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

return Detector
