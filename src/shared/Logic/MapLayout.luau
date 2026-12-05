--!strict
-- Cenário calculado a partir de Config/Map (puro, testado no Lune): caixas e discos (Pieces),
-- triângulos para o que tem forma livre (Triangles: tons do chão, morros e dunas) e as áreas em
-- que nenhum esconderijo nasce (KeepOuts). X e Z a partir do centro do mapa, Y a partir do chão.

export type Piece = {
	Group: string,
	-- "Block" ou "Disc" (cilindro em pé: SX e SZ são o diâmetro).
	Shape: string,
	X: number,
	Y: number,
	Z: number,
	SX: number,
	SY: number,
	SZ: number,
	-- Giro em volta do eixo vertical (radianos).
	Yaw: number,
	Color: string,
	Material: string,
	Collide: boolean,
}

export type Vertex = { X: number, Y: number, Z: number }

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

-- Pegada de um morro ou duna vista de cima, já com a folga: elipse com o eixo A girado Yaw.
export type Footprint = { X: number, Z: number, A: number, B: number, Yaw: number }

-- Raio de um contorno do mapa na direção do ângulo: "Crater", "Canyon" ou "Cliff".
export type Outline = (name: string, angle: number) -> number

local MapLayout = {}

local TAU = math.pi * 2

-- Número entre 0 e 1 que depende só da semente e dos índices.
function MapLayout.Noise(seed: number, index: number, salt: number): number
	local value = math.sin(index * 12.9898 + salt * 78.233 + seed * 37.719) * 43758.5453
	return value - math.floor(value)
end

local function between(low: number, high: number, t: number): number
	return low + (high - low) * t
end

local function disc(group: string, radius: number, top: number, thickness: number, color: string): Piece
	return {
		Group = group,
		Shape = "Disc",
		X = 0,
		Y = top - thickness / 2,
		Z = 0,
		SX = radius * 2,
		SY = thickness,
		SZ = radius * 2,
		Yaw = 0,
		Color = color,
		Material = "Sand",
		Collide = false,
	}
end

-- Caixa de pé apoiada em `bottom`, centrada em (x, z).
local function box(
	group: string,
	x: number,
	z: number,
	bottom: number,
	size: { number },
	yaw: number,
	color: string,
	collide: boolean
): Piece
	return {
		Group = group,
		Shape = "Block",
		X = x,
		Y = bottom + size[2] / 2,
		Z = z,
		SX = size[1],
		SY = size[2],
		SZ = size[3],
		Yaw = yaw,
		Color = color,
		Material = "SmoothPlastic",
		Collide = collide,
	}
end

-- Giro que deita o eixo X da peça na direção (dx, dz).
local function yawAlong(dx: number, dz: number): number
	return math.atan2(-dz, dx)
end

-- Giro que deita o eixo X da peça sobre o contorno, no ângulo dado.
local function outlineYaw(radiusAt: (angle: number) -> number, angle: number): number
	local step = 0.01
	local before, after = radiusAt(angle - step), radiusAt(angle + step)
	return yawAlong(
		math.cos(angle + step) * after - math.cos(angle - step) * before,
		math.sin(angle + step) * after - math.sin(angle - step) * before
	)
end

local function ground(config: any, pieces: { Piece })
	local floor = config.Floor
	local base = disc("Ground", floor.Radius, floor.Top, floor.Thickness, floor.Color)
	base.Collide = true
	table.insert(pieces, base)
	local cracks = floor.Cracks
	for index = 1, cracks.Count do
		local angle = (index + MapLayout.Noise(config.Seed, index, 1) * 0.6) / cracks.Count * TAU
		local length = between(cracks.MinLength, cracks.MaxLength, MapLayout.Noise(config.Seed, index, 2))
		local radius = cracks.StartRadius + length / 2
		local piece = box(
			"Crater",
			math.cos(angle) * radius,
			math.sin(angle) * radius,
			floor.Crater.Top - 0.15,
			{ cracks.Width, 0.2, length },
			math.pi / 2 - angle,
			cracks.Color,
			false
		)
		piece.Material = "Neon"
		table.insert(pieces, piece)
	end
end

local function scraps(config: any, pieces: { Piece })
	local wreck = config.Wreck.Scraps
	for index = 1, wreck.Count do
		local angle = (index + MapLayout.Noise(config.Seed, index, 3) * 0.7) / wreck.Count * TAU
		local radius = between(wreck.MinRadius, wreck.MaxRadius, MapLayout.Noise(config.Seed, index, 4))
		local width = between(1.5, 4, MapLayout.Noise(config.Seed, index, 5))
		local height = between(0.6, 2.4, MapLayout.Noise(config.Seed, index, 6))
		local piece = box(
			"Scraps",
			math.cos(angle) * radius,
			math.sin(angle) * radius,
			config.Floor.Top,
			{ width, height, width * 0.6 },
			MapLayout.Noise(config.Seed, index, 7) * math.pi,
			wreck.Color,
			true
		)
		piece.Material = "Metal"
		table.insert(pieces, piece)
	end
end

-- Borda de pedra por fora da cerca da Cratera, aberta diante dos portões.
local function rim(config: any, outline: Outline, pieces: { Piece })
	local settings = config.Rim
	local function radiusAt(angle: number): number
		return outline("Crater", angle) + settings.Offset
	end
	local entrances = settings.EntranceDegrees
	local count = 0
	for gate, degrees in entrances do
		local following = entrances[gate % #entrances + 1]
		local from, to = math.rad(degrees), math.rad(degrees + (following - degrees) % 360)
		local start = from + (settings.EntranceWidth + settings.RockLength) / 2 / radiusAt(from)
		local finish = to - (settings.EntranceWidth + settings.RockLength) / 2 / radiusAt(to)
		for rock = 0, settings.RocksPerArc - 1 do
			count += 1
			local angle = start + (finish - start) * rock / math.max(1, settings.RocksPerArc - 1)
			local radius = radiusAt(angle)
			local x, z = math.cos(angle) * radius, math.sin(angle) * radius
			local height =
				between(settings.MinHeight, settings.MaxHeight, MapLayout.Noise(config.Seed, count, 8))
			local yaw = outlineYaw(radiusAt, angle)
				+ math.rad(settings.YawJitterDegrees) * (MapLayout.Noise(config.Seed, count, 9) * 2 - 1)
			local color = settings.Colors[count % #settings.Colors + 1]
			table.insert(
				pieces,
				box(
					"Rim",
					x,
					z,
					config.Floor.Top,
					{ settings.RockLength, height, settings.RockDepth },
					yaw,
					color,
					true
				)
			)
			-- Uma em cada duas ganha um topo claro, menor: as camadas da rocha.
			if count % 2 == 0 then
				table.insert(
					pieces,
					box(
						"Rim",
						x,
						z,
						config.Floor.Top + height,
						{ settings.RockLength * 0.55, 2.5, settings.RockDepth * 0.7 },
						yaw,
						settings.CapColor,
						true
					)
				)
			end
		end
	end
end

local function cliff(config: any, outline: Outline, pieces: { Piece })
	local settings = config.Horizon.Cliff
	for segment = 1, settings.Segments do
		local from = (segment - 1) / settings.Segments * TAU
		local to = segment / settings.Segments * TAU
		local push = settings.RadialJitter * MapLayout.Noise(config.Seed, segment, 10)
		local bottom = config.Floor.Top
		for level, layer in settings.Layers do
			local out = push + layer.Setback
			local fromRadius, toRadius = outline("Cliff", from) + out, outline("Cliff", to) + out
			local ax, az = math.cos(from) * fromRadius, math.sin(from) * fromRadius
			local bx, bz = math.cos(to) * toRadius, math.sin(to) * toRadius
			local length = math.sqrt((bx - ax) ^ 2 + (bz - az) ^ 2) + settings.Overlap
			local height =
				between(layer.MinHeight, layer.MaxHeight, MapLayout.Noise(config.Seed, segment, 10 + level))
			table.insert(
				pieces,
				box(
					"Horizon",
					(ax + bx) / 2,
					(az + bz) / 2,
					bottom,
					{ length, height, settings.Depth },
					yawAlong(bx - ax, bz - az),
					layer.Color,
					-- Só o pé do paredão segura o jogador.
					level == 1
				)
			)
			bottom += height
		end
	end
end

local function mesas(config: any, outline: Outline, pieces: { Piece })
	local settings = config.Horizon.Mesas
	for index = 1, settings.Count do
		local angle = (index + MapLayout.Noise(config.Seed, index, 20) * 0.6) / settings.Count * TAU
		local radius = outline("Cliff", angle)
			+ between(settings.MinOffset, settings.MaxOffset, MapLayout.Noise(config.Seed, index, 21))
		local width = between(settings.MinWidth, settings.MaxWidth, MapLayout.Noise(config.Seed, index, 22))
		local total = between(settings.MinHeight, settings.MaxHeight, MapLayout.Noise(config.Seed, index, 23))
		local turn = MapLayout.Noise(config.Seed, index, 24) * math.pi / 2
		local bottom = config.Floor.Top
		for _, layer in settings.Layers do
			local height = total * layer.Share
			local side = width * layer.Width
			-- Duas caixas cruzadas a 45° fazem uma coluna de oito lados.
			for cross = 0, 1 do
				table.insert(
					pieces,
					box(
						"Horizon",
						math.cos(angle) * radius,
						math.sin(angle) * radius,
						bottom,
						-- A segunda é um fio mais baixa, para os topos não disputarem a mesma face.
						{ side, height - cross * 0.4, side },
						turn + cross * math.pi / 4,
						layer.Color,
						false
					)
				)
			end
			bottom += height
		end
	end
end

function MapLayout.Pieces(config: any, outline: Outline): { Piece }
	local pieces: { Piece } = {}
	ground(config, pieces)
	scraps(config, pieces)
	rim(config, outline, pieces)
	cliff(config, outline, pieces)
	mesas(config, outline, pieces)
	return pieces
end

local function triangle(
	group: string,
	a: Vertex,
	b: Vertex,
	c: Vertex,
	thickness: number,
	color: string,
	material: string,
	collide: boolean
): Triangle
	return {
		Group = group,
		A = a,
		B = b,
		C = c,
		Thickness = thickness,
		Color = color,
		Material = material,
		Collide = collide,
	}
end

-- Tom do chão com o contorno da zona: um leque de triângulos, sem colisão.
local function tint(
	config: any,
	outline: Outline,
	group: string,
	name: string,
	settings: any,
	triangles: { Triangle }
)
	local segments = config.Floor.TintSegments
	local thickness = 0.2
	local y = settings.Top - thickness / 2
	local function corner(index: number): Vertex
		local angle = index / segments * TAU
		local radius = outline(name, angle) + settings.Margin
		return { X = math.cos(angle) * radius, Y = y, Z = math.sin(angle) * radius }
	end
	for index = 1, segments do
		table.insert(
			triangles,
			triangle(
				group,
				{ X = 0, Y = y, Z = 0 },
				corner(index - 1),
				corner(index),
				thickness,
				settings.Color,
				"Sand",
				false
			)
		)
	end
end

-- Elevação entre duas elipses: a da base no chão e a do topo, `height` acima. A e B são os raios
-- ao longo do eixo (cos yaw, sin yaw) e atravessado; Shift desloca o topo para o lado.
type Mound = {
	Group: string,
	X: number,
	Z: number,
	Yaw: number,
	Bottom: number,
	Height: number,
	A: number,
	B: number,
	TopA: number,
	TopB: number,
	Shift: number,
	Sides: number,
	Jitter: number,
	Seed: number,
	Color: string,
	CapColor: string,
	Material: string,
}

local function mound(shape: Mound, triangles: { Triangle })
	local cos, sin = math.cos(shape.Yaw), math.sin(shape.Yaw)
	local function vertex(along: number, across: number, y: number): Vertex
		return {
			X = shape.X + along * cos - across * sin,
			Y = y,
			Z = shape.Z + along * sin + across * cos,
		}
	end
	local base: { Vertex } = {}
	local top: { Vertex } = {}
	for index = 1, shape.Sides do
		local turn = index / shape.Sides * TAU
		-- O ruído só encolhe: a pegada nunca passa de A e B.
		local scale = 1 - shape.Jitter * MapLayout.Noise(shape.Seed, index, 40)
		base[index] = vertex(math.cos(turn) * shape.A * scale, math.sin(turn) * shape.B * scale, shape.Bottom)
		top[index] = vertex(
			math.cos(turn) * shape.TopA * scale,
			math.sin(turn) * shape.TopB * scale + shape.Shift,
			shape.Bottom + shape.Height
		)
	end
	local function add(a: Vertex, b: Vertex, c: Vertex, color: string)
		table.insert(triangles, triangle(shape.Group, a, b, c, 1, color, shape.Material, true))
	end
	for index = 1, shape.Sides do
		local following = index % shape.Sides + 1
		add(base[index], base[following], top[following], shape.Color)
		add(base[index], top[following], top[index], shape.Color)
	end
	for index = 2, shape.Sides - 1 do
		add(top[1], top[index], top[index + 1], shape.CapColor)
	end
end

-- Morros: dois degraus, como as mesas do horizonte, com subida que dá para andar.
local function hills(config: any, triangles: { Triangle })
	local settings = config.Hills
	for index, hill in settings.List do
		local angle = math.rad(hill.Degrees)
		local colors = settings.Colors[hill.Style]
		local x, z = math.cos(angle) * hill.Distance, math.sin(angle) * hill.Distance
		local bottom = config.Floor.Top
		for tier, step in { hill, hill.Cap } do
			mound({
				Group = "Hills",
				X = x,
				Z = z,
				Yaw = angle,
				Bottom = bottom,
				Height = step.Height,
				A = step.Radius,
				B = step.Radius,
				TopA = step.TopRadius,
				TopB = step.TopRadius,
				Shift = 0,
				Sides = settings.Sides,
				Jitter = settings.Jitter,
				Seed = config.Seed + index * 10 + tier,
				Color = colors[tier],
				CapColor = colors[3],
				Material = "SmoothPlastic",
			}, triangles)
			bottom += step.Height
		end
	end
end

-- Dunas: compridas na volta do mapa, com um lado suave e outro mais íngreme.
local function dunes(config: any, triangles: { Triangle })
	local settings = config.Dunes
	for index, dune in settings.List do
		local angle = math.rad(dune.Degrees)
		mound({
			Group = "Dunes",
			X = math.cos(angle) * dune.Distance,
			Z = math.sin(angle) * dune.Distance,
			Yaw = angle + math.pi / 2 + math.rad(dune.Turn),
			Bottom = config.Floor.Top,
			Height = dune.Height,
			A = dune.Length / 2,
			B = dune.Width / 2,
			TopA = dune.Length / 2 * settings.CrestLength,
			TopB = dune.Width / 2 * settings.CrestWidth,
			Shift = dune.Width / 2 * settings.CrestShift,
			Sides = settings.Sides,
			Jitter = settings.Jitter,
			Seed = config.Seed + index * 7,
			Color = settings.Color,
			CapColor = settings.CrestColor,
			Material = "Sand",
		}, triangles)
	end
end

function MapLayout.Triangles(config: any, outline: Outline): { Triangle }
	local triangles: { Triangle } = {}
	tint(config, outline, "Ground", "Canyon", config.Floor.Canyon, triangles)
	tint(config, outline, "Crater", "Crater", config.Floor.Crater, triangles)
	hills(config, triangles)
	dunes(config, triangles)
	return triangles
end

-- Pegadas dos morros e dunas com a folga de Map.FeatureMargin.
function MapLayout.KeepOuts(config: any): { Footprint }
	local margin = config.FeatureMargin
	local list: { Footprint } = {}
	for _, hill in config.Hills.List do
		local angle = math.rad(hill.Degrees)
		table.insert(list, {
			X = math.cos(angle) * hill.Distance,
			Z = math.sin(angle) * hill.Distance,
			A = hill.Radius + margin,
			B = hill.Radius + margin,
			Yaw = 0,
		})
	end
	for _, dune in config.Dunes.List do
		local angle = math.rad(dune.Degrees)
		table.insert(list, {
			X = math.cos(angle) * dune.Distance,
			Z = math.sin(angle) * dune.Distance,
			A = dune.Length / 2 + margin,
			B = dune.Width / 2 + margin,
			Yaw = angle + math.pi / 2 + math.rad(dune.Turn),
		})
	end
	return list
end

-- Menor e maior distância ao centro do mapa ocupadas pela peça, vista de cima.
function MapLayout.RadialSpan(piece: Piece): (number, number)
	local center = math.sqrt(piece.X * piece.X + piece.Z * piece.Z)
	if piece.Shape == "Disc" then
		return math.max(0, center - piece.SX / 2), center + piece.SX / 2
	end
	local cos, sin = math.cos(piece.Yaw), math.sin(piece.Yaw)
	-- O centro do mapa visto pelos eixos da peça.
	local localX = -piece.X * cos + piece.Z * sin
	local localZ = -piece.X * sin - piece.Z * cos
	local dx = math.max(0, math.abs(localX) - piece.SX / 2)
	local dz = math.max(0, math.abs(localZ) - piece.SZ / 2)
	local farX = math.abs(localX) + piece.SX / 2
	local farZ = math.abs(localZ) + piece.SZ / 2
	return math.sqrt(dx * dx + dz * dz), math.sqrt(farX * farX + farZ * farZ)
end

-- O ponto (x, z) cai dentro da peça, vista de cima?
function MapLayout.Covers(piece: Piece, x: number, z: number): boolean
	local dx, dz = x - piece.X, z - piece.Z
	if piece.Shape == "Disc" then
		return dx * dx + dz * dz <= (piece.SX / 2) ^ 2
	end
	local cos, sin = math.cos(piece.Yaw), math.sin(piece.Yaw)
	local localX = dx * cos - dz * sin
	local localZ = dx * sin + dz * cos
	return math.abs(localX) <= piece.SX / 2 and math.abs(localZ) <= piece.SZ / 2
end

-- Quatro cantos da peça vista de cima.
function MapLayout.Corners(piece: Piece): { { X: number, Z: number } }
	local cos, sin = math.cos(piece.Yaw), math.sin(piece.Yaw)
	local corners = {}
	for _, side in { { -1, -1 }, { -1, 1 }, { 1, -1 }, { 1, 1 } } do
		local localX, localZ = side[1] * piece.SX / 2, side[2] * piece.SZ / 2
		table.insert(corners, {
			X = piece.X + localX * cos + localZ * sin,
			Z = piece.Z - localX * sin + localZ * cos,
		})
	end
	return corners
end

return MapLayout
