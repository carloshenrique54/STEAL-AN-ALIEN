--!strict
-- Geometria pura dos terrenos e da sala da base (sem serviços do Roblox, testável no Lune).
-- Coordenadas locais da base: X para a direita, Z para trás; a frente (porta) fica em -Z
-- e aponta para o centro do anel.

export type Point = { X: number, Z: number }

export type Room = {
	Width: number,
	Depth: number,
	WallHeight: number,
	DoorWidth: number,
	Chambers: { Point },
	Spawn: Point,
	CollectPanel: Point,
	UnloadPanel: Point,
	MutationMachine: Point,
	-- Botão da Trava da Porta (parede esquerda, depois do Painel de Descarga).
	LockPanel: Point,
	-- Computador do Laboratório (parede esquerda, depois da Trava), virado para o meio da sala.
	LabComputer: Point,
}

local CHAMBER_SPACING = 12
local FRONT_CLEARANCE = 24
local SIDE_MARGIN = 6

local BaseLayout = {}

BaseLayout.CHAMBER_SIZE = 8
BaseLayout.CHAMBER_SPACING = CHAMBER_SPACING
-- Lado da base da Câmara de Mutação; o console fica ao lado, virado para o meio da sala.
BaseLayout.MACHINE_SIZE = 9
-- Mesa do computador: largura ao longo da parede e fundo.
BaseLayout.COMPUTER_WIDTH = 6
BaseLayout.COMPUTER_DEPTH = 3
-- Comprimento das paredes do corredor de segurança (lasers), a partir da porta.
BaseLayout.CORRIDOR_LENGTH = 8
-- Distância, para fora da porta, onde é posto quem é expulso de uma base trancada.
BaseLayout.EXPEL_DISTANCE = 6

-- O ponto (nas coordenadas da base) está dentro da sala, com a folga dada?
function BaseLayout.Contains(room: Room, x: number, z: number, margin: number): boolean
	return math.abs(x) <= room.Width / 2 + margin and math.abs(z) <= room.Depth / 2 + margin
end

function BaseLayout.OutsideDoor(room: Room): Point
	return { X = 0, Z = -room.Depth / 2 - BaseLayout.EXPEL_DISTANCE }
end

-- Z local de um ponto a `depth` studs para dentro da porta.
function BaseLayout.FromDoor(room: Room, depth: number): number
	return -room.Depth / 2 + depth
end

-- Centro do terreno de índice 1..count num anel de raio radius.
function BaseLayout.PlotPosition(index: number, count: number, radius: number): Point
	local angle = (index - 1) / count * 2 * math.pi
	return { X = math.cos(angle) * radius, Z = math.sin(angle) * radius }
end

function BaseLayout.Columns(chamberCount: number): number
	return if chamberCount <= 6 then 3 else 4
end

-- Sala única com as câmaras em fileiras a partir da porta: a câmara 1 é a mais próxima da entrada.
-- Provisório até a Etapa 5, quando os níveis ganham salas separadas.
function BaseLayout.Room(chamberCount: number): Room
	local columns = BaseLayout.Columns(chamberCount)
	local rows = math.ceil(chamberCount / columns)
	local width = columns * CHAMBER_SPACING + SIDE_MARGIN * 2
	local depth = rows * CHAMBER_SPACING + FRONT_CLEARANCE

	local chambers: { Point } = {}
	for i = 1, chamberCount do
		local row = (i - 1) // columns
		local column = (i - 1) % columns
		table.insert(chambers, {
			X = (column - (columns - 1) / 2) * CHAMBER_SPACING,
			Z = -depth / 2 + FRONT_CLEARANCE + CHAMBER_SPACING / 2 + row * CHAMBER_SPACING,
		})
	end

	return {
		Width = width,
		Depth = depth,
		WallHeight = 16,
		DoorWidth = 10,
		Chambers = chambers,
		Spawn = { X = 0, Z = -depth / 2 + 10 },
		CollectPanel = { X = width / 2 - 4, Z = -depth / 2 + 6 },
		UnloadPanel = { X = -(width / 2 - 4), Z = -depth / 2 + 6 },
		MutationMachine = { X = width / 2 - 6, Z = -depth / 2 + 18 },
		LockPanel = { X = -(width / 2 - 4), Z = -depth / 2 + 17 },
		LabComputer = { X = -(width / 2 - 2), Z = -depth / 2 + 28 },
	}
end

return BaseLayout
