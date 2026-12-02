--!strict
-- Monta a base em greybox (blocos provisórios) a partir do layout puro.
-- Contrato usado pelos próximos sistemas (manter os nomes ao trocar pela arte final):
--   Base (Model)               atributos Level, OwnerUserId
--     Structure (Folder)       piso, paredes, letreiro
--     Door (Model)             Panel (Part) — fica aberta até a Etapa 7 (Trava da Porta)
--     Chambers (Folder)        Chamber<N> (Model, atributo Slot) com Pedestal, Light, Glass,
--                              e o Attachment AlienSpot no Pedestal
--     CollectPanel (Part)      Painel de Coleta (Etapa 3)
--     UnloadPanel (Part)       Painel de Descarga da Mochila (Etapa 4c)
--     Spawn (Part)             onde o dono aparece

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local BaseLayout = require(ReplicatedStorage.Shared.Logic.BaseLayout)
local BaseLevels = require(ReplicatedStorage.Shared.Config.BaseLevels)

local FLOOR_HEIGHT = 1
local DOOR_HEIGHT = 10
local CHAMBER_GLASS_HEIGHT = 9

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
	makePart({
		Name = "Panel",
		Size = Vector3.new(room.DoorWidth, DOOR_HEIGHT, 0.6),
		CFrame = pivot * CFrame.new(0, FLOOR_HEIGHT + DOOR_HEIGHT / 2, -room.Depth / 2 - 0.5),
		Color = Colors.Wood,
		Material = Enum.Material.WoodPlanks,
		Transparency = 1,
		CanCollide = false,
	}, door)
	door:SetAttribute("Locked", false)
	door.Parent = parent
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
			Material = Enum.Material.Glass,
			Transparency = 0.6,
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

local BaseBuilder = {}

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
