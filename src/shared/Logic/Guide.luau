--!strict
-- Caminho da seta no chão: de onde o jogador está até o destino, saindo e entrando pela porta e
-- contornando a própria base. Coordenadas locais da base (ver Logic/BaseLayout). Lógica pura,
-- testada no Lune.

export type Point = { X: number, Z: number }
-- Medidas da sala (um BaseLayout.Room serve). A porta fica no meio da parede em -Z.
export type Room = { Width: number, Depth: number, DoorWidth: number }

local CORNER_MARGIN = 6
-- Folga em volta das paredes ao ver se um trecho passa por dentro delas.
local WALL_MARGIN = 2
-- Quão para dentro e para fora da porta ficam os pontos de passagem.
local DOOR_DEPTH = 5
local DOOR_OUTSIDE = 6

local Guide = {}

local function contains(room: Room, point: Point): boolean
	return math.abs(point.X) <= room.Width / 2 and math.abs(point.Z) <= room.Depth / 2
end

local function distance(a: Point, b: Point): number
	return math.sqrt((a.X - b.X) ^ 2 + (a.Z - b.Z) ^ 2)
end

-- O trecho passa por dentro do retângulo de meios-lados (halfX, halfZ)?
function Guide.Crosses(a: Point, b: Point, halfX: number, halfZ: number): boolean
	local enter, leave = 0, 1
	for _, axis in { { a.X, b.X - a.X, halfX }, { a.Z, b.Z - a.Z, halfZ } } do
		local start, delta, half = axis[1], axis[2], axis[3]
		if delta == 0 then
			if math.abs(start) >= half then
				return false
			end
		else
			local first, second = (-half - start) / delta, (half - start) / delta
			enter = math.max(enter, math.min(first, second))
			leave = math.min(leave, math.max(first, second))
			if enter >= leave then
				return false
			end
		end
	end
	return true
end

-- Menor caminho por fora da sala, passando pelos cantos quando as paredes estão no meio.
local function around(room: Room, from: Point, to: Point): { Point }
	local halfX, halfZ = room.Width / 2 + WALL_MARGIN, room.Depth / 2 + WALL_MARGIN
	if not Guide.Crosses(from, to, halfX, halfZ) then
		return { to }
	end
	local cornerX, cornerZ = room.Width / 2 + CORNER_MARGIN, room.Depth / 2 + CORNER_MARGIN
	local nodes: { Point } = {
		from,
		{ X = -cornerX, Z = -cornerZ },
		{ X = cornerX, Z = -cornerZ },
		{ X = cornerX, Z = cornerZ },
		{ X = -cornerX, Z = cornerZ },
		to,
	}
	local cost: { number } = {}
	local previous: { number } = {}
	local done: { [number]: boolean } = {}
	cost[1] = 0
	while true do
		local current: number? = nil
		for index in nodes do
			if not done[index] and cost[index] and (not current or cost[index] < cost[current]) then
				current = index
			end
		end
		if not current or current == #nodes then
			break
		end
		done[current] = true
		for index, node in nodes do
			if not done[index] and not Guide.Crosses(nodes[current], node, halfX, halfZ) then
				local total = cost[current] + distance(nodes[current], node)
				if not cost[index] or total < cost[index] then
					cost[index] = total
					previous[index] = current
				end
			end
		end
	end
	if not previous[#nodes] then
		return { to }
	end
	local path: { Point } = {}
	local index = #nodes
	while index > 1 do
		table.insert(path, 1, nodes[index])
		index = previous[index]
	end
	return path
end

local function append(path: { Point }, more: { Point })
	for _, point in more do
		table.insert(path, point)
	end
end

-- Pontos a seguir, na ordem, sem incluir o ponto de partida; o último é o destino.
function Guide.Path(room: Room, from: Point, to: Point): { Point }
	local fromInside = contains(room, from)
	local toInside = contains(room, to)
	if fromInside and toInside then
		return { to }
	end
	local inner = { X = 0, Z = -room.Depth / 2 + DOOR_DEPTH }
	local outer = { X = 0, Z = -room.Depth / 2 - DOOR_OUTSIDE }
	local path: { Point } = {}
	-- Já está no vão da porta (ou alinhado com ele): não volta ao ponto que ficou para trás.
	local aligned = math.abs(from.X) < room.DoorWidth / 2 - 1
	if fromInside then
		if not aligned or from.Z > inner.Z + 1 then
			table.insert(path, inner)
		end
		table.insert(path, outer)
		append(path, around(room, outer, to))
	elseif toInside then
		local atDoor = aligned and from.Z < -room.Depth / 2 + 1 and from.Z > outer.Z - 1
		if not atDoor then
			append(path, around(room, from, outer))
		end
		table.insert(path, inner)
		table.insert(path, to)
	else
		append(path, around(room, from, to))
	end
	return path
end

return Guide
