--!strict
-- Contas dos efeitos de ação: tempo de voo do disparo, arco dos pedaços e tamanho do ganho.

export type Flight = { Speed: number, MinSeconds: number, MaxSeconds: number }
export type GainRule = { BigMinimum: number, BigSeconds: number }

local ActionFx = {}

function ActionFx.FlightSeconds(flight: Flight, distance: number): number
	return math.clamp(distance / flight.Speed, flight.MinSeconds, flight.MaxSeconds)
end

-- Deslocamento de um pedaço jogado com a velocidade (x, y, z), depois de `time` segundos.
function ActionFx.Arc(
	x: number,
	y: number,
	z: number,
	gravity: number,
	time: number
): (number, number, number)
	return x * time, y * time - gravity * time * time / 2, z * time
end

function ActionFx.IsBigGain(rule: GainRule, amount: number, perSecond: number): boolean
	return amount >= math.max(rule.BigMinimum, perSecond * rule.BigSeconds)
end

return ActionFx
