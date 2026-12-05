--!strict
-- Contornos do mapa: um raio que muda com o ângulo, para nada ser um círculo certinho (puro,
-- testado no Lune). O ângulo é atan2(z, x), a partir do centro do mapa.

-- Lobes = quantas barrigas dá numa volta; Degrees = ângulo em que uma delas é máxima.
export type Wave = { Lobes: number, Amplitude: number, Degrees: number }
export type Profile = { Radius: number, Waves: { Wave }? }

local SAMPLES = 720

local Shape = {}

function Shape.Radius(profile: Profile, angle: number): number
	local radius = profile.Radius
	local waves = profile.Waves
	if waves then
		for _, wave in waves do
			radius += wave.Amplitude * math.cos(wave.Lobes * (angle - math.rad(wave.Degrees)))
		end
	end
	return radius
end

-- Os dois raios de uma faixa entre contornos, na direção do ângulo.
function Shape.Band(inner: Profile, outer: Profile): (angle: number) -> (number, number)
	return function(angle: number)
		return Shape.Radius(inner, angle), Shape.Radius(outer, angle)
	end
end

-- Raio do contorno na direção do ponto.
function Shape.RadiusToward(profile: Profile, x: number, z: number): number
	return Shape.Radius(profile, math.atan2(z, x))
end

-- Quanto o ponto está para dentro do contorno, medido a partir do centro (negativo = fora).
function Shape.Depth(profile: Profile, x: number, z: number): number
	return Shape.RadiusToward(profile, x, z) - math.sqrt(x * x + z * z)
end

-- Menor e maior raio do contorno.
function Shape.Bounds(profile: Profile): (number, number)
	local low, high = math.huge, -math.huge
	for step = 0, SAMPLES - 1 do
		local radius = Shape.Radius(profile, step / SAMPLES * 2 * math.pi)
		low, high = math.min(low, radius), math.max(high, radius)
	end
	return low, high
end

-- Ponto do contorno no ângulo, afastado `offset` studs do centro.
function Shape.Point(profile: Profile, angle: number, offset: number?): (number, number)
	local radius = Shape.Radius(profile, angle) + (offset or 0)
	return math.cos(angle) * radius, math.sin(angle) * radius
end

return Shape
