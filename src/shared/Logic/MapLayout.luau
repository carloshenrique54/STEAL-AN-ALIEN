--!strict
-- Peças do cenário calculadas a partir de Config/Map (puro, testado no Lune). Cada peça é uma
-- caixa ou um disco em pé; X e Z a partir do centro do mapa, Y a partir do chão (GroundY).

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

local MapLayout = {}

-- Número entre 0 e 1 que depende só da semente e dos índices.
function MapLayout.Noise(seed: number, index: number, salt: number): number
	local value = math.sin(index * 12.9898 + salt * 78.233 + seed * 37.719) * 43758.5453
	return value - math.floor(value)
end

local function between(low: number, high: number, t: number): number
	return low + (high - low) * t
end

-- Giro que põe o eixo X da peça deitado na circunferência e o eixo Z apontando para fora.
local function tangentYaw(angle: number): number
	return math.pi / 2 - angle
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

-- Caixa de pé apoiada em `bottom`, no ponto (radius, angle).
local function block(
	group: string,
	radius: number,
	angle: number,
	bottom: number,
	size: { number },
	yaw: number,
	color: string,
	collide: boolean
): Piece
	return {
		Group = group,
		Shape = "Block",
		X = math.cos(angle) * radius,
		Y = bottom + size[2] / 2,
		Z = math.sin(angle) * radius,
		SX = size[1],
		SY = size[2],
		SZ = size[3],
		Yaw = yaw,
		Color = color,
		Material = "SmoothPlastic",
		Collide = collide,
	}
end

local function ground(config: any, pieces: { Piece })
	local floor = config.Floor
	local base = disc("Ground", floor.Radius, floor.Top, floor.Thickness, floor.Color)
	base.Collide = true
	table.insert(pieces, base)
	-- Os tingimentos não colidem: ficam um fio acima do chão que segura o jogador.
	table.insert(pieces, disc("Ground", floor.Canyon.Radius, floor.Canyon.Top, 1, floor.Canyon.Color))
	table.insert(pieces, disc("Crater", floor.Crater.Radius, floor.Crater.Top, 1, floor.Crater.Color))
	local cracks = floor.Cracks
	for index = 1, cracks.Count do
		local angle = (index + MapLayout.Noise(config.Seed, index, 1) * 0.6) / cracks.Count * 2 * math.pi
		local length = between(cracks.MinLength, cracks.MaxLength, MapLayout.Noise(config.Seed, index, 2))
		local piece = block(
			"Crater",
			cracks.StartRadius + length / 2,
			angle,
			floor.Crater.Top - 0.15,
			{ cracks.Width, 0.2, length },
			tangentYaw(angle),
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
		local angle = (index + MapLayout.Noise(config.Seed, index, 3) * 0.7) / wreck.Count * 2 * math.pi
		local radius = between(wreck.MinRadius, wreck.MaxRadius, MapLayout.Noise(config.Seed, index, 4))
		local width = between(1.5, 4, MapLayout.Noise(config.Seed, index, 5))
		local height = between(0.6, 2.4, MapLayout.Noise(config.Seed, index, 6))
		local piece = block(
			"Scraps",
			radius,
			angle,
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

local function rim(config: any, pieces: { Piece })
	local settings = config.Rim
	local entrances = settings.EntranceDegrees
	local halfGap = settings.EntranceWidth / 2 / settings.Radius
	local halfRock = settings.RockLength / 2 / settings.Radius
	local count = 0
	for gate, degrees in entrances do
		local following = entrances[gate % #entrances + 1]
		local start = math.rad(degrees) + halfGap + halfRock
		local span = math.rad((following - degrees) % 360) - 2 * (halfGap + halfRock)
		for rock = 0, settings.RocksPerArc - 1 do
			count += 1
			local angle = start + span * rock / math.max(1, settings.RocksPerArc - 1)
			local height =
				between(settings.MinHeight, settings.MaxHeight, MapLayout.Noise(config.Seed, count, 8))
			local jitter = math.rad(settings.YawJitterDegrees)
				* (MapLayout.Noise(config.Seed, count, 9) * 2 - 1)
			local color = settings.Colors[count % #settings.Colors + 1]
			table.insert(
				pieces,
				block(
					"Rim",
					settings.Radius,
					angle,
					config.Floor.Top,
					{ settings.RockLength, height, settings.RockDepth },
					tangentYaw(angle) + jitter,
					color,
					true
				)
			)
			-- Uma em cada duas ganha um topo claro, menor: as camadas da rocha.
			if count % 2 == 0 then
				table.insert(
					pieces,
					block(
						"Rim",
						settings.Radius,
						angle,
						config.Floor.Top + height,
						{ settings.RockLength * 0.55, 2.5, settings.RockDepth * 0.7 },
						tangentYaw(angle) + jitter,
						settings.CapColor,
						true
					)
				)
			end
		end
	end
end

local function cliff(config: any, pieces: { Piece })
	local settings = config.Horizon.Cliff
	for segment = 1, settings.Segments do
		local angle = segment / settings.Segments * 2 * math.pi
		local radius = settings.Radius + settings.RadialJitter * MapLayout.Noise(config.Seed, segment, 10)
		local bottom = config.Floor.Top
		for level, layer in settings.Layers do
			local height =
				between(layer.MinHeight, layer.MaxHeight, MapLayout.Noise(config.Seed, segment, 10 + level))
			table.insert(
				pieces,
				block(
					"Horizon",
					radius + layer.Setback,
					angle,
					bottom,
					{ settings.SegmentLength, height, settings.Depth },
					tangentYaw(angle),
					layer.Color,
					-- Só o pé do paredão segura o jogador.
					level == 1
				)
			)
			bottom += height
		end
	end
end

local function mesas(config: any, pieces: { Piece })
	local settings = config.Horizon.Mesas
	for index = 1, settings.Count do
		local angle = (index + MapLayout.Noise(config.Seed, index, 20) * 0.6) / settings.Count * 2 * math.pi
		local radius =
			between(settings.MinRadius, settings.MaxRadius, MapLayout.Noise(config.Seed, index, 21))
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
					block(
						"Horizon",
						radius,
						angle,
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

function MapLayout.Pieces(config: any): { Piece }
	local pieces: { Piece } = {}
	ground(config, pieces)
	scraps(config, pieces)
	rim(config, pieces)
	cliff(config, pieces)
	mesas(config, pieces)
	return pieces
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

return MapLayout
