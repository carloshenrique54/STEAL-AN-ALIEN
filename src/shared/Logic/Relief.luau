--!strict
-- Chão irregular (puro, testado no Lune): montes de areia feitos de triângulos. As ondulações
-- espalhadas pelo mapa e a altura em qualquer ponto saem da mesma lista, então tudo o que é posto
-- no chão pousa no que se vê. X e Z a partir do centro do mapa, Y a partir do chão.

export type Vertex = { X: number, Y: number, Z: number }

-- Mesmo formato de Logic/MapLayout.Triangle (declarado aqui para a lógica não depender dela).
export type Triangle = {
	Group: string,
	A: Vertex,
	B: Vertex,
	C: Vertex,
	Thickness: number,
	Color: string,
	Material: string,
	Collide: boolean,
}

-- Anel entre a base e o cume: Scale = tamanho em relação à base; Rise = fração da altura.
export type Layer = { Scale: number, Rise: number }

export type Heap = {
	Group: string,
	X: number,
	Z: number,
	Radius: number,
	-- Altura do cume e da borda enterrada.
	Height: number,
	Bottom: number,
	Sides: number,
	-- Quanto os cantos podem encolher (o monte nunca passa de Radius) e o cume sair do meio.
	Jitter: number,
	Lean: number,
	Seed: number,
	Layers: { Layer },
	Color: string,
	-- Cor da faixa de cima, até o cume.
	TopColor: string,
}

export type Circle = { X: number, Z: number, Radius: number }

export type Swell = {
	X: number,
	Z: number,
	Radius: number,
	Height: number,
	Style: string,
	Triangles: { Triangle },
}

-- Raio de um contorno do mapa na direção do ângulo: "Crater", "Canyon" ou "Cliff".
export type Outline = (name: string, angle: number) -> number

local TAU = math.pi * 2
local THICKNESS = 0.6
-- Pontos da borda conferidos para a ondulação caber inteira na faixa.
local EDGE_SAMPLES = 12

local Relief = {}

local function noise(seed: number, index: number, salt: number): number
	local value = math.sin(index * 12.9898 + salt * 78.233 + seed * 37.719) * 43758.5453
	return value - math.floor(value)
end

function Relief.Heap(heap: Heap): { Triangle }
	local stretch: { number } = {}
	local turn = noise(heap.Seed, 0, 61) * TAU
	for index = 1, heap.Sides do
		stretch[index] = 1 - heap.Jitter * noise(heap.Seed, index, 60)
	end
	local function ring(scale: number, y: number): { Vertex }
		local corners: { Vertex } = {}
		for index = 1, heap.Sides do
			local angle = turn + index / heap.Sides * TAU
			local radius = heap.Radius * scale * stretch[index]
			corners[index] =
				{ X = heap.X + math.cos(angle) * radius, Y = y, Z = heap.Z + math.sin(angle) * radius }
		end
		return corners
	end

	local rings = { ring(1, heap.Bottom) }
	for _, layer in heap.Layers do
		table.insert(rings, ring(layer.Scale, heap.Bottom + (heap.Height - heap.Bottom) * layer.Rise))
	end
	local lean = heap.Radius * heap.Lean * noise(heap.Seed, 0, 62)
	local leanAngle = noise(heap.Seed, 0, 63) * TAU
	local apex = {
		X = heap.X + math.cos(leanAngle) * lean,
		Y = heap.Height,
		Z = heap.Z + math.sin(leanAngle) * lean,
	}

	local triangles: { Triangle } = {}
	local function add(a: Vertex, b: Vertex, c: Vertex, color: string)
		table.insert(triangles, {
			Group = heap.Group,
			A = a,
			B = b,
			C = c,
			Thickness = THICKNESS,
			Color = color,
			Material = "Sand",
			Collide = true,
		})
	end
	for level = 1, #rings do
		local below, above = rings[level], rings[level + 1]
		for index = 1, heap.Sides do
			local following = index % heap.Sides + 1
			if above then
				add(below[index], below[following], above[following], heap.Color)
				add(below[index], above[following], above[index], heap.Color)
			else
				add(below[index], below[following], apex, heap.TopColor)
			end
		end
	end
	return triangles
end

-- Altura do triângulo em (x, z), ou nil se o ponto cai fora dele (visto de cima).
local function heightOn(triangle: Triangle, x: number, z: number): number?
	local a, b, c = triangle.A, triangle.B, triangle.C
	local area = (b.Z - c.Z) * (a.X - c.X) + (c.X - b.X) * (a.Z - c.Z)
	if math.abs(area) < 1e-9 then
		return nil
	end
	local u = ((b.Z - c.Z) * (x - c.X) + (c.X - b.X) * (z - c.Z)) / area
	local v = ((c.Z - a.Z) * (x - c.X) + (a.X - c.X) * (z - c.Z)) / area
	local w = 1 - u - v
	if u < -1e-6 or v < -1e-6 or w < -1e-6 then
		return nil
	end
	return u * a.Y + v * b.Y + w * c.Y
end

-- Altura do chão acima do plano em (x, z): a ondulação mais alta ali, ou 0.
function Relief.HeightAt(swells: { Swell }, x: number, z: number): number
	local best = 0
	for _, swell in swells do
		local dx, dz = x - swell.X, z - swell.Z
		if dx * dx + dz * dz <= swell.Radius * swell.Radius then
			for _, triangle in swell.Triangles do
				local y = heightOn(triangle, x, z)
				if y and y > best then
					best = y
				end
			end
		end
	end
	return best
end

-- Onde nenhuma ondulação encosta: terrenos das bases, barracas, morros e dunas.
function Relief.Blocked(
	map: any,
	plots: { { X: number, Z: number } },
	plotSize: number,
	stalls: { { Degrees: number, Distance: number } }
): { Circle }
	local settings = map.Relief
	local blocked: { Circle } = {}
	local function add(x: number, z: number, radius: number)
		table.insert(blocked, { X = x, Z = z, Radius = radius })
	end
	local function polar(degrees: number, distance: number, radius: number)
		local angle = math.rad(degrees)
		add(math.cos(angle) * distance, math.sin(angle) * distance, radius)
	end
	for _, plot in plots do
		-- Cobre os cantos do quadrado, com folga.
		add(plot.X, plot.Z, plotSize * 0.75)
	end
	for _, stall in stalls do
		polar(stall.Degrees, stall.Distance, settings.StallRadius)
	end
	for _, hill in map.Hills.List do
		polar(hill.Degrees, hill.Distance, hill.Radius + settings.FeatureGap)
	end
	for _, dune in map.Dunes.List do
		polar(dune.Degrees, dune.Distance, dune.Length / 2 + settings.FeatureGap)
	end
	return blocked
end

-- Faixa de raios livre de cada tom do chão, na direção do ângulo.
local function span(map: any, outline: Outline, style: string, angle: number): (number, number)
	if style == "Crater" then
		return map.Wreck.KeepOutRadius + 2, outline("Crater", angle) - 3
	elseif style == "Canyon" then
		-- Por fora das pedras da borda da Cratera.
		return outline("Crater", angle) + map.Rim.Offset + map.Rim.RockDepth / 2 + 5,
			outline("Canyon", angle) - 3
	end
	return outline("Canyon", angle) + 3, outline("Cliff", angle) - map.Horizon.Cliff.Depth / 2 - 2
end

local function fits(
	map: any,
	outline: Outline,
	style: string,
	blocked: { Circle },
	x: number,
	z: number,
	radius: number
): boolean
	for _, circle in blocked do
		if (x - circle.X) ^ 2 + (z - circle.Z) ^ 2 < (radius + circle.Radius) ^ 2 then
			return false
		end
	end
	for sample = 1, EDGE_SAMPLES do
		local turn = sample / EDGE_SAMPLES * TAU
		local px, pz = x + math.cos(turn) * radius, z + math.sin(turn) * radius
		local from, to = span(map, outline, style, math.atan2(pz, px))
		local distance = math.sqrt(px * px + pz * pz)
		if distance < from or distance > to then
			return false
		end
	end
	return true
end

-- As ondulações do mapa. Sempre o mesmo sorteio (Map.Seed).
function Relief.Build(map: any, outline: Outline, blocked: { Circle }): { Swell }
	local settings = map.Relief
	local swells: { Swell } = {}
	for order, style in { "Desert", "Canyon", "Crater" } do
		local band = settings.Bands[style]
		local seed = map.Seed + order * 101
		local placed = 0
		for attempt = 1, settings.Attempts do
			if placed >= band.Count then
				break
			end
			local angle = noise(seed, attempt, 70) * TAU
			local from, to = span(map, outline, style, angle)
			local distance = math.sqrt(from * from + (to * to - from * from) * noise(seed, attempt, 71))
			local x, z = math.cos(angle) * distance, math.sin(angle) * distance
			local size = noise(seed, attempt, 72)
			local radius = band.MinRadius + (band.MaxRadius - band.MinRadius) * size
			local apart = true
			for _, other in swells do
				local gap = (radius + other.Radius) * settings.Spacing
				if (x - other.X) ^ 2 + (z - other.Z) ^ 2 < gap * gap then
					apart = false
					break
				end
			end
			if not apart or not fits(map, outline, style, blocked, x, z, radius) then
				continue
			end
			placed += 1
			local height = math.min(
				band.MinHeight + (band.MaxHeight - band.MinHeight) * noise(seed, attempt, 73),
				radius * settings.MaxSteepness
			)
			local color = band.Colors[placed % #band.Colors + 1]
			table.insert(swells, {
				X = x,
				Z = z,
				Radius = radius,
				Height = height,
				Style = style,
				Triangles = Relief.Heap({
					Group = "Relief",
					X = x,
					Z = z,
					Radius = radius,
					Height = height,
					Bottom = settings.Bottom,
					Sides = settings.Sides,
					Jitter = settings.Jitter,
					Lean = settings.Lean,
					Seed = seed + attempt,
					Layers = settings.Layers,
					Color = color,
					TopColor = color,
				}),
			})
		end
	end
	return swells
end

return Relief
