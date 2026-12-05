--!strict
-- Monta a base em greybox (blocos provisórios) a partir do layout puro.
-- Contrato usado pelos próximos sistemas (manter os nomes ao trocar pela arte final):
--   Base (Model)               atributos Level, OwnerUserId
--     Structure (Folder)       piso, paredes, letreiro e as paredes do corredor (com lasers)
--     Door (Model)             atributo Locked; Panel (Part, sólida só quando trancada) e
--                              AlarmLamp (Part, pisca durante um roubo)
--     Chambers (Folder)        Chamber<N> (Model, atributo Slot) com Pedestal, Light, Glass,
--                              e o Attachment AlienSpot no Pedestal
--     CollectPanel (Part)      Painel de Coleta (Etapa 3)
--     UnloadPanel (Part)       Painel de Descarga da Mochila (Etapa 4c)
--     LockPanel (Part)         botão da Trava da Porta (Etapa 7)
--     Lasers (Folder)          só nos níveis com lasers: Laser<N> (Model, atributos Depth e
--                              Phase, tag SecurityLaser) com os feixes
--     MutationMachine (Model)  Pad (com o Attachment AlienSpot), PadLight, Tube, Cap e
--                              Console (com Screen)
--     LabComputer (Model)      mesa, gabinete e Monitor (com Screen): abre o Laboratório
--     Spawn (Part)             onde o dono aparece

local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local BaseLayout = require(ReplicatedStorage.Shared.Logic.BaseLayout)
local BaseLevels = require(ReplicatedStorage.Shared.Config.BaseLevels)
local Security = require(ReplicatedStorage.Shared.Config.Security)

local FLOOR_HEIGHT = 1
local DOOR_HEIGHT = 10
local CHAMBER_GLASS_HEIGHT = 9
local BEAM_HEIGHTS = { 1.2, 2.8, 4.4, 6, 7.6, 9.2 }

local Colors = {
	Wall = Color3.fromRGB(232, 240, 242),
	Floor = Color3.fromRGB(120, 128, 135),
	Metal = Color3.fromRGB(150, 158, 165),
	Stripe = Color3.fromRGB(255, 204, 0),
	Neon = Color3.fromRGB(0, 229, 255),
	Glass = Color3.fromRGB(190, 240, 255),
	Wood = Color3.fromRGB(124, 84, 52),
	ChamberLight = Color3.fromRGB(255, 255, 255),
	Orange = Color3.fromRGB(255, 140, 0),
	Mutation = Color3.fromRGB(150, 255, 90),
	Danger = Color3.fromRGB(255, 45, 45),
	LampOff = Color3.fromRGB(110, 40, 40),
	ScreenDark = Color3.fromRGB(30, 33, 62),
}

type PartSpec = {
	Name: string,
	Size: Vector3,
	CFrame: CFrame,
	Color: Color3,
	Material: Enum.Material?,
	Transparency: number?,
	CanCollide: boolean?,
}

local function makePart(spec: PartSpec, parent: Instance): Part
	local part = Instance.new("Part")
	part.Name = spec.Name
	part.Anchored = true
	part.Size = spec.Size
	part.CFrame = spec.CFrame
	part.Color = spec.Color
	part.Material = spec.Material or Enum.Material.SmoothPlastic
	part.Transparency = spec.Transparency or 0
	part.CanCollide = if spec.CanCollide == nil then true else spec.CanCollide
	part.TopSurface = Enum.SurfaceType.Smooth
	part.BottomSurface = Enum.SurfaceType.Smooth
	part.Parent = parent
	return part
end

local function buildStructure(room: BaseLayout.Room, pivot: CFrame, parent: Instance)
	local w, d, h = room.Width, room.Depth, room.WallHeight
	local wallY = FLOOR_HEIGHT + h / 2

	makePart({
		Name = "Floor",
		Size = Vector3.new(w + 2, FLOOR_HEIGHT, d + 2),
		CFrame = pivot * CFrame.new(0, FLOOR_HEIGHT / 2, 0),
		Color = Colors.Floor,
		Material = Enum.Material.DiamondPlate,
	}, parent)

	makePart({
		Name = "WallBack",
		Size = Vector3.new(w + 2, h, 1),
		CFrame = pivot * CFrame.new(0, wallY, d / 2 + 0.5),
		Color = Colors.Wall,
	}, parent)
	makePart({
		Name = "WallLeft",
		Size = Vector3.new(1, h, d),
		CFrame = pivot * CFrame.new(-w / 2 - 0.5, wallY, 0),
		Color = Colors.Wall,
	}, parent)
	makePart({
		Name = "WallRight",
		Size = Vector3.new(1, h, d),
		CFrame = pivot * CFrame.new(w / 2 + 0.5, wallY, 0),
		Color = Colors.Wall,
	}, parent)

	-- Parede da frente com o vão da porta.
	local segment = (w + 2 - room.DoorWidth) / 2
	for _, side in { -1, 1 } do
		makePart({
			Name = if side < 0 then "WallFrontLeft" else "WallFrontRight",
			Size = Vector3.new(segment, h, 1),
			CFrame = pivot * CFrame.new(side * (room.DoorWidth / 2 + segment / 2), wallY, -d / 2 - 0.5),
			Color = Colors.Wall,
		}, parent)
	end
	makePart({
		Name = "Lintel",
		Size = Vector3.new(room.DoorWidth, h - DOOR_HEIGHT, 1),
		CFrame = pivot * CFrame.new(0, FLOOR_HEIGHT + DOOR_HEIGHT + (h - DOOR_HEIGHT) / 2, -d / 2 - 0.5),
		Color = Colors.Wall,
	}, parent)
	makePart({
		Name = "DoorStripe",
		Size = Vector3.new(room.DoorWidth, 0.1, 3),
		CFrame = pivot * CFrame.new(0, FLOOR_HEIGHT + 0.05, -d / 2 + 1),
		Color = Colors.Stripe,
		CanCollide = false,
	}, parent)
end

local function buildSign(room: BaseLayout.Room, pivot: CFrame, ownerName: string, parent: Instance)
	local sign = makePart({
		Name = "Sign",
		Size = Vector3.new(room.DoorWidth + 10, 3, 0.4),
		CFrame = pivot * CFrame.new(0, FLOOR_HEIGHT + room.WallHeight + 1.5, -room.Depth / 2 - 0.5),
		Color = Colors.Metal,
		Material = Enum.Material.Metal,
	}, parent)

	local gui = Instance.new("SurfaceGui")
	gui.Face = Enum.NormalId.Front
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.PixelsPerStud = 40
	gui.Parent = sign

	local label = Instance.new("TextLabel")
	label.Size = UDim2.fromScale(1, 1)
	label.BackgroundTransparency = 1
	label.Font = Enum.Font.FredokaOne
	label.TextScaled = true
	label.TextColor3 = Colors.Neon
	label.TextStrokeTransparency = 0
	label.Text = `LABORATÓRIO DE {string.upper(ownerName)}`
	label.Parent = gui
end

local function buildDoor(room: BaseLayout.Room, pivot: CFrame, parent: Instance)
	local door = Instance.new("Model")
	door.Name = "Door"
	local panel = makePart({
		Name = "Panel",
		Size = Vector3.new(room.DoorWidth, DOOR_HEIGHT, 0.6),
		CFrame = pivot * CFrame.new(0, FLOOR_HEIGHT + DOOR_HEIGHT / 2, -room.Depth / 2 - 0.5),
		Color = Colors.Wood,
		Material = Enum.Material.WoodPlanks,
		Transparency = 1,
		CanCollide = false,
	}, door)
	panel.CanQuery = false
	panel.CanTouch = false
	local lamp = makePart({
		Name = "AlarmLamp",
		Size = Vector3.new(2, 2, 2),
		CFrame = pivot * CFrame.new(0, FLOOR_HEIGHT + DOOR_HEIGHT + 1.2, -room.Depth / 2 - 1.4),
		Color = Colors.LampOff,
		CanCollide = false,
	}, door)
	lamp.Shape = Enum.PartType.Ball
	door:SetAttribute("Locked", false)
	door.Parent = parent
end

-- Corredor de entrada com os feixes. O ritmo é calculado no cliente (visual) e no servidor
-- (quem é derrubado) por shared/Logic/Laser.
local function buildLasers(room: BaseLayout.Room, pivot: CFrame, structure: Instance, base: Instance)
	local length = BaseLayout.CORRIDOR_LENGTH
	for _, side in { -1, 1 } do
		makePart({
			Name = if side < 0 then "CorridorLeft" else "CorridorRight",
			Size = Vector3.new(1, DOOR_HEIGHT, length),
			CFrame = pivot * CFrame.new(
				side * (room.DoorWidth / 2 + 0.5),
				FLOOR_HEIGHT + DOOR_HEIGHT / 2,
				BaseLayout.FromDoor(room, length / 2)
			),
			Color = Colors.Metal,
			Material = Enum.Material.Metal,
		}, structure)
	end

	local lasers = Instance.new("Folder")
	lasers.Name = "Lasers"
	for index, row in Security.Lasers.Rows do
		local laser = Instance.new("Model")
		laser.Name = `Laser{index}`
		laser:SetAttribute("Depth", row.Depth)
		laser:SetAttribute("Phase", row.Phase)
		for beamIndex, height in BEAM_HEIGHTS do
			local beam = makePart({
				Name = `Beam{beamIndex}`,
				Size = Vector3.new(room.DoorWidth, 0.2, 0.2),
				CFrame = pivot * CFrame.new(0, FLOOR_HEIGHT + height, BaseLayout.FromDoor(room, row.Depth)),
				Color = Colors.Danger,
				Material = Enum.Material.Neon,
				CanCollide = false,
			}, laser)
			beam.CanQuery = false
			beam.CanTouch = false
			beam.CastShadow = false
		end
		CollectionService:AddTag(laser, "SecurityLaser")
		laser.Parent = lasers
	end
	lasers.Parent = base
end

local function buildChamber(slot: number, point: BaseLayout.Point, pivot: CFrame, parent: Instance)
	local size = BaseLayout.CHAMBER_SIZE
	local base = pivot * CFrame.new(point.X, FLOOR_HEIGHT, point.Z)

	local chamber = Instance.new("Model")
	chamber.Name = `Chamber{slot}`
	chamber:SetAttribute("Slot", slot)

	local pedestal = makePart({
		Name = "Pedestal",
		Size = Vector3.new(size, 1, size),
		CFrame = base * CFrame.new(0, 0.5, 0),
		Color = Colors.Metal,
		Material = Enum.Material.Metal,
	}, chamber)
	makePart({
		Name = "Light",
		Size = Vector3.new(size - 1, 0.1, size - 1),
		CFrame = base * CFrame.new(0, 1.05, 0),
		Color = Colors.ChamberLight,
		Material = Enum.Material.Neon,
		CanCollide = false,
	}, chamber)

	local glass = Instance.new("Folder")
	glass.Name = "Glass"
	local glassY = 1 + CHAMBER_GLASS_HEIGHT / 2
	local sides = {
		{
			Size = Vector3.new(size, CHAMBER_GLASS_HEIGHT, 0.2),
			Offset = Vector3.new(0, glassY, -size / 2 + 0.1),
		},
		{
			Size = Vector3.new(size, CHAMBER_GLASS_HEIGHT, 0.2),
			Offset = Vector3.new(0, glassY, size / 2 - 0.1),
		},
		{
			Size = Vector3.new(0.2, CHAMBER_GLASS_HEIGHT, size),
			Offset = Vector3.new(-size / 2 + 0.1, glassY, 0),
		},
		{
			Size = Vector3.new(0.2, CHAMBER_GLASS_HEIGHT, size),
			Offset = Vector3.new(size / 2 - 0.1, glassY, 0),
		},
		{ Size = Vector3.new(size, 0.2, size), Offset = Vector3.new(0, 1 + CHAMBER_GLASS_HEIGHT, 0) },
	}
	for index, side in sides do
		makePart({
			Name = `Glass{index}`,
			Size = side.Size,
			CFrame = base * CFrame.new(side.Offset),
			Color = Colors.Glass,
			-- Não usar o material Glass: ele esconde o que for translúcido lá dentro.
			Transparency = 0.85,
		}, glass)
	end
	glass.Parent = chamber

	local spot = Instance.new("Attachment")
	spot.Name = "AlienSpot"
	spot.Position = Vector3.new(0, 0.5, 0)
	spot.Parent = pedestal

	chamber.Parent = parent
end

local function buildPanel(
	name: string,
	point: BaseLayout.Point,
	yaw: number,
	screenColor: Color3,
	pivot: CFrame,
	parent: Instance
)
	local panel = makePart({
		Name = name,
		Size = Vector3.new(3, 5, 1),
		CFrame = pivot * CFrame.new(point.X, FLOOR_HEIGHT + 2.5, point.Z) * CFrame.Angles(0, yaw, 0),
		Color = Colors.Metal,
		Material = Enum.Material.Metal,
	}, parent)
	makePart({
		Name = "Screen",
		Size = Vector3.new(2.4, 2, 0.1),
		CFrame = panel.CFrame * CFrame.new(0, 1, -0.55),
		Color = screenColor,
		Material = Enum.Material.Neon,
		CanCollide = false,
	}, panel)
end

local function buildMachine(point: BaseLayout.Point, pivot: CFrame, parent: Instance)
	local size = BaseLayout.MACHINE_SIZE
	local base = pivot * CFrame.new(point.X, FLOOR_HEIGHT, point.Z)
	local upright = CFrame.Angles(0, 0, math.pi / 2)

	local machine = Instance.new("Model")
	machine.Name = "MutationMachine"

	local pad = makePart({
		Name = "Pad",
		Size = Vector3.new(size, 1, size),
		CFrame = base * CFrame.new(0, 0.5, 0),
		Color = Colors.Metal,
		Material = Enum.Material.Metal,
	}, machine)
	makePart({
		Name = "PadLight",
		Size = Vector3.new(size - 1, 0.1, size - 1),
		CFrame = base * CFrame.new(0, 1.05, 0),
		Color = Colors.Mutation,
		Material = Enum.Material.Neon,
		CanCollide = false,
	}, machine)
	local tube = makePart({
		Name = "Tube",
		Size = Vector3.new(CHAMBER_GLASS_HEIGHT, size - 1, size - 1),
		CFrame = base * CFrame.new(0, 1 + CHAMBER_GLASS_HEIGHT / 2, 0) * upright,
		Color = Colors.Glass,
		Transparency = 0.82,
	}, machine)
	tube.Shape = Enum.PartType.Cylinder
	local cap = makePart({
		Name = "Cap",
		Size = Vector3.new(1, size - 0.5, size - 0.5),
		CFrame = base * CFrame.new(0, 1.5 + CHAMBER_GLASS_HEIGHT, 0) * upright,
		Color = Colors.Metal,
		Material = Enum.Material.Metal,
	}, machine)
	cap.Shape = Enum.PartType.Cylinder
	local console = makePart({
		Name = "Console",
		Size = Vector3.new(3, 3.5, 1),
		CFrame = base * CFrame.new(-size / 2 - 1, 1.75, 0) * CFrame.Angles(0, math.pi / 2, 0),
		Color = Colors.Metal,
		Material = Enum.Material.Metal,
	}, machine)
	makePart({
		Name = "Screen",
		Size = Vector3.new(2.4, 1.6, 0.1),
		CFrame = console.CFrame * CFrame.new(0, 0.6, -0.55),
		Color = Colors.Mutation,
		Material = Enum.Material.Neon,
		CanCollide = false,
	}, console)

	local spot = Instance.new("Attachment")
	spot.Name = "AlienSpot"
	spot.Position = Vector3.new(0, 0.5, 0)
	spot.Parent = pad

	machine.Parent = parent
end

-- Computador do Laboratório: mesa com gabinete, teclado e monitor, na parede esquerda. A frente
-- (-Z local) aponta para o meio da sala.
local function buildComputer(point: BaseLayout.Point, pivot: CFrame, parent: Instance)
	local width, depth = BaseLayout.COMPUTER_WIDTH, BaseLayout.COMPUTER_DEPTH
	local base = pivot * CFrame.new(point.X, FLOOR_HEIGHT, point.Z) * CFrame.Angles(0, -math.pi / 2, 0)

	local computer = Instance.new("Model")
	computer.Name = "LabComputer"

	local function piece(
		name: string,
		size: Vector3,
		offset: Vector3,
		color: Color3,
		material: Enum.Material?,
		solid: boolean?
	): Part
		return makePart({
			Name = name,
			Size = size,
			CFrame = base * CFrame.new(offset),
			Color = color,
			Material = material,
			CanCollide = solid == true,
		}, computer)
	end

	piece("Desk", Vector3.new(width, 0.4, depth), Vector3.new(0, 2.8, 0), Colors.Wall, nil, true)
	piece(
		"DeskStripe",
		Vector3.new(width, 0.15, 0.15),
		Vector3.new(0, 2.8, -depth / 2 - 0.05),
		Colors.Neon,
		Enum.Material.Neon
	)
	for _, side in { -1, 1 } do
		piece(
			"Leg",
			Vector3.new(0.4, 2.6, depth - 0.4),
			Vector3.new(side * (width / 2 - 0.3), 1.3, 0),
			Colors.Metal,
			Enum.Material.Metal,
			true
		)
	end
	piece(
		"Tower",
		Vector3.new(1.2, 2.2, 2),
		Vector3.new(1.7, 1.1, 0.2),
		Colors.Metal,
		Enum.Material.Metal,
		true
	)
	piece(
		"TowerLight",
		Vector3.new(0.2, 1.4, 0.1),
		Vector3.new(1.7, 1.2, -0.85),
		Colors.Mutation,
		Enum.Material.Neon
	)
	piece("Keyboard", Vector3.new(2.6, 0.2, 1), Vector3.new(-0.4, 3.1, -0.6), Colors.Metal)
	piece("Keys", Vector3.new(2.3, 0.08, 0.7), Vector3.new(-0.4, 3.22, -0.6), Colors.Neon, Enum.Material.Neon)
	piece("Stand", Vector3.new(0.5, 1, 0.4), Vector3.new(0, 3.5, 0.8), Colors.Metal, Enum.Material.Metal)

	local monitor = piece(
		"Monitor",
		Vector3.new(4.6, 3, 0.4),
		Vector3.new(0, 5.3, 0.8),
		Colors.Metal,
		Enum.Material.Metal,
		true
	)
	local screen = makePart({
		Name = "Screen",
		Size = Vector3.new(4.1, 2.5, 0.1),
		CFrame = monitor.CFrame * CFrame.new(0, 0, -0.24),
		Color = Colors.ScreenDark,
		CanCollide = false,
	}, monitor)
	piece("Lamp", Vector3.new(0.5, 0.5, 0.5), Vector3.new(1.9, 7.05, 0.8), Colors.Stripe, Enum.Material.Neon).Shape =
		Enum.PartType.Ball

	local gui = Instance.new("SurfaceGui")
	gui.Face = Enum.NormalId.Front
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.PixelsPerStud = 40
	gui.LightInfluence = 0
	gui.Parent = screen
	local words = Instance.new("TextLabel")
	words.Size = UDim2.new(1, -16, 1, -16)
	words.Position = UDim2.fromOffset(8, 8)
	words.BackgroundTransparency = 1
	words.Font = Enum.Font.FredokaOne
	words.TextScaled = true
	words.TextColor3 = Colors.Neon
	words.Text = "LAB"
	words.Parent = gui

	computer.Parent = parent
end

local BaseBuilder = {}

-- Porta Blindada fechada ou aberta. Nível 1: tábuas; nível 2 em diante: metal.
-- O cliente do dono (e de quem está fugindo de dentro) tira a colisão localmente.
function BaseBuilder.SetDoorLocked(base: Model, locked: boolean)
	local door = base:FindFirstChild("Door")
	local panel = door and door:FindFirstChild("Panel")
	if not door or not panel or not panel:IsA("BasePart") then
		return
	end
	local level = base:GetAttribute("Level")
	local metal = type(level) == "number" and level >= 2
	panel.Material = if metal then Enum.Material.DiamondPlate else Enum.Material.WoodPlanks
	panel.Color = if metal then Colors.Metal else Colors.Wood
	panel.Transparency = if locked then 0 else 1
	panel.CanCollide = locked
	panel.CanQuery = locked
	door:SetAttribute("Locked", locked)
end

function BaseBuilder.Build(level: number, pivot: CFrame, ownerName: string): Model
	local levelConfig = BaseLevels.List[math.clamp(level, 1, BaseLevels.Max)]
	local room = BaseLayout.Room(levelConfig.Chambers)

	local base = Instance.new("Model")
	base.Name = "Base"
	base.ModelStreamingMode = Enum.ModelStreamingMode.Atomic
	base:SetAttribute("Level", levelConfig.Level)

	local structure = Instance.new("Folder")
	structure.Name = "Structure"
	buildStructure(room, pivot, structure)
	buildSign(room, pivot, ownerName, structure)
	structure.Parent = base

	buildDoor(room, pivot, base)

	local chambers = Instance.new("Folder")
	chambers.Name = "Chambers"
	for slot, point in room.Chambers do
		buildChamber(slot, point, pivot, chambers)
	end
	chambers.Parent = base

	-- Painel de Coleta (direita, ciano) e Painel de Descarga da Mochila (esquerda, laranja).
	buildPanel("CollectPanel", room.CollectPanel, math.pi / 2, Colors.Neon, pivot, base)
	buildPanel("UnloadPanel", room.UnloadPanel, -math.pi / 2, Colors.Orange, pivot, base)
	-- Botão da Trava (vermelho) e, a partir do nível dos lasers, o corredor de segurança.
	buildPanel("LockPanel", room.LockPanel, -math.pi / 2, Colors.Danger, pivot, base)
	if levelConfig.Level >= Security.Lasers.MinBaseLevel then
		buildLasers(room, pivot, structure, base)
	end

	buildMachine(room.MutationMachine, pivot, base)
	buildComputer(room.LabComputer, pivot, base)

	-- Spawn olhando para as câmaras (fundo da sala).
	makePart({
		Name = "Spawn",
		Size = Vector3.new(4, 1, 4),
		CFrame = pivot
			* CFrame.new(room.Spawn.X, FLOOR_HEIGHT + 0.5, room.Spawn.Z)
			* CFrame.Angles(0, math.pi, 0),
		Color = Colors.Neon,
		Transparency = 1,
		CanCollide = false,
	}, base)

	base.WorldPivot = pivot
	return base
end

return BaseBuilder
