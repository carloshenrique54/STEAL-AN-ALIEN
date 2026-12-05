--!strict
-- Onde o mercador deveria estar a cada instante e como ele chega lá (puro; a rotina vem de
-- Config/ShopRoutines). A posição é um caminho (do meio da loja até um ponto) e quanto já andou nele.

export type Spot = {
	Via: { { number } }?,
	At: { number },
	Face: { number },
}

export type Stop = {
	Spot: string,
	Activity: string,
	Seconds: number,
	Prop: string?,
}

export type Routine = {
	Hub: { number },
	-- Flutua em vez de andar.
	Floats: boolean?,
	Spots: { [string]: Spot },
	Stops: { Stop },
}

export type Place = { Spot: string, Along: number }

export type Plan = {
	Spot: string,
	Along: number,
	-- A parada em curso; nil no caminho.
	Stop: Stop?,
	-- No caminho de ida, a parada para onde vai.
	Next: Stop?,
	Elapsed: number,
}

export type GlideConfig = {
	-- Quanto o corpo demora para alcançar o ponto do caminho: arranca, freia e faz curva macio.
	Seconds: number,
	-- Passa a andar acima de uma velocidade e só para depois de ficar abaixo da outra um tempo.
	StartSpeed: number,
	StopSpeed: number,
	StopAfter: number,
}

export type Body = { X: number, Z: number, Walking: boolean, Slow: number }

local ShopRoutine = {}

-- O corpo na tela atrás do ponto (x, z) do caminho. Devolve o corpo novo e o deslocamento no quadro.
function ShopRoutine.Glide(
	config: GlideConfig,
	body: Body?,
	x: number,
	z: number,
	delta: number
): (Body, number, number)
	if not body then
		return { X = x, Z = z, Walking = false, Slow = 0 }, 0, 0
	end
	local ease = 1 - math.exp(-delta / config.Seconds)
	local dx, dz = (x - body.X) * ease, (z - body.Z) * ease
	local speed = math.sqrt(dx * dx + dz * dz) / math.max(delta, 1e-4)
	local walking = body.Walking
	local slow = if speed < config.StopSpeed then body.Slow + delta else 0
	if speed > config.StartSpeed then
		walking = true
	elseif slow >= config.StopAfter then
		walking = false
	end
	return { X = body.X + dx, Z = body.Z + dz, Walking = walking, Slow = slow }, dx, dz
end

function ShopRoutine.Path(routine: Routine, spot: string): { { number } }
	local target = routine.Spots[spot]
	local points = { routine.Hub }
	local via: { { number } } = target.Via or {}
	for _, point in via do
		table.insert(points, point)
	end
	table.insert(points, target.At)
	return points
end

function ShopRoutine.Length(routine: Routine, spot: string): number
	local points = ShopRoutine.Path(routine, spot)
	local total = 0
	for index = 2, #points do
		local a, b = points[index - 1], points[index]
		total += math.sqrt((b[1] - a[1]) ^ 2 + (b[2] - a[2]) ^ 2)
	end
	return total
end

-- Ponto a `along` studs do meio da loja e a direção do caminho ali (saindo do meio).
function ShopRoutine.Point(routine: Routine, spot: string, along: number): (number, number, number, number)
	local points = ShopRoutine.Path(routine, spot)
	local left = math.max(along, 0)
	for index = 2, #points do
		local a, b = points[index - 1], points[index]
		local dx, dz = b[1] - a[1], b[2] - a[2]
		local length = math.sqrt(dx * dx + dz * dz)
		if length > 0 and (left <= length or index == #points) then
			local part = math.min(left / length, 1)
			return a[1] + dx * part, a[2] + dz * part, dx / length, dz / length
		end
		left -= length
	end
	return points[1][1], points[1][2], 0, -1
end

-- Um ciclo: para cada parada, vai, fica e volta ao meio.
function ShopRoutine.Duration(routine: Routine, speed: number): number
	local total = 0
	for _, stop in routine.Stops do
		total += ShopRoutine.Length(routine, stop.Spot) * 2 / speed + stop.Seconds
	end
	return total
end

function ShopRoutine.Sample(routine: Routine, speed: number, time: number): Plan
	local left = time % ShopRoutine.Duration(routine, speed)
	for _, stop in routine.Stops do
		local length = ShopRoutine.Length(routine, stop.Spot)
		local walk = length / speed
		if left < walk then
			return { Spot = stop.Spot, Along = left * speed, Stop = nil, Next = stop, Elapsed = left }
		end
		left -= walk
		if left < stop.Seconds then
			return { Spot = stop.Spot, Along = length, Stop = stop, Elapsed = left }
		end
		left -= stop.Seconds
		if left < walk then
			return { Spot = stop.Spot, Along = length - left * speed, Stop = nil, Elapsed = left }
		end
		left -= walk
	end
	local first = routine.Stops[1]
	return { Spot = first.Spot, Along = 0, Stop = nil, Elapsed = 0 }
end

-- Anda até `step` studs na direção do alvo, voltando ao meio para trocar de caminho. Devolve o
-- lugar novo, quanto andou e se andou para fora (1) ou de volta (-1).
function ShopRoutine.Follow(
	routine: Routine,
	place: Place,
	spot: string,
	along: number,
	step: number
): (Place, number, number)
	local current, moved, way = place.Along, 0, 1
	local name = place.Spot
	if name ~= spot then
		local back = math.min(current, step)
		current -= back
		moved += back
		step -= back
		way = -1
		if current > 0 then
			return { Spot = name, Along = current }, moved, way
		end
		name = spot
	end
	local goal = math.clamp(along, 0, ShopRoutine.Length(routine, name))
	local change = math.clamp(goal - current, -step, step)
	if change ~= 0 then
		way = if change > 0 then 1 else -1
	end
	return { Spot = name, Along = current + change }, moved + math.abs(change), way
end

return ShopRoutine
