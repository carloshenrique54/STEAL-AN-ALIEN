--!strict
-- Monta as peças de Logic/GearLayout e Logic/WatchLayout. Usado pelo servidor (no personagem) e
-- pela prévia da tela de aparência no cliente.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local BackpackConfig = require(ReplicatedStorage.Shared.Config.Backpack)
local Loadout = require(ReplicatedStorage.Shared.Config.Loadout)
local BackpackLogic = require(ReplicatedStorage.Shared.Logic.Backpack)
local GearLayout = require(ReplicatedStorage.Shared.Logic.GearLayout)
local WatchLayout = require(ReplicatedStorage.Shared.Logic.WatchLayout)

local METAL = Color3.fromRGB(150, 160, 176)
local DARK = Color3.fromRGB(46, 50, 62)
local GLASS = Color3.fromRGB(190, 240, 255)
local TANK = BackpackConfig.Tank

local Gear = {}

Gear.ToolName = "CaptureTool"
Gear.MuzzleName = "Muzzle"

local function paint(part: BasePart, role: GearLayout.Role, main: Color3)
	part.Material = Enum.Material.SmoothPlastic
	if role == "Main" then
		part.Color = main
	elseif role == "Metal" then
		part.Color = METAL
	elseif role == "Dark" then
		part.Color = DARK
	elseif role == "Glass" then
		part.Color = GLASS
		part.Material = Enum.Material.Glass
		part.Transparency = 0.55
	elseif role == "Field" then
		part.Color = main
		part.Material = Enum.Material.ForceField
		part.Transparency = 0.35
	else
		part.Color = main:Lerp(Color3.new(1, 1, 1), 0.3)
		part.Material = Enum.Material.Neon
	end
end

local function newPart(name: string, parent: Instance): Part
	local part = Instance.new("Part")
	part.Name = name
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.Massless = true
	part.CastShadow = false
	part.TopSurface = Enum.SurfaceType.Smooth
	part.BottomSurface = Enum.SurfaceType.Smooth
	part.Parent = parent
	return part
end

local function build(model: Model, spec: GearLayout.Part, main: Color3, origin: CFrame)
	local part = newPart(spec.Name, model)
	local x, y, z = spec.Size[1], spec.Size[2], spec.Size[3]
	local at = origin
		* CFrame.new(spec.At[1], spec.At[2], spec.At[3])
		* CFrame.Angles(math.rad(spec.Tilt or 0), 0, 0)
	if spec.Shape == "Ball" then
		part.Shape = Enum.PartType.Ball
		part.Size = Vector3.new(x, y, z)
	elseif spec.Shape == "Cylinder" then
		-- O cilindro do Roblox deita no eixo X: gira até o eixo pedido.
		part.Shape = Enum.PartType.Cylinder
		if spec.Axis == "Y" then
			part.Size = Vector3.new(y, x, z)
			at *= CFrame.Angles(0, 0, math.rad(90))
		elseif spec.Axis == "Z" then
			part.Size = Vector3.new(z, y, x)
			at *= CFrame.Angles(0, math.rad(90), 0)
		else
			part.Size = Vector3.new(x, y, z)
		end
	else
		part.Size = Vector3.new(x, y, z)
	end
	part.CFrame = at
	paint(part, spec.Role, main)
end

local function colorOf(id: string, fallback: string): Color3
	local color = Loadout.ColorById[id] or Loadout.ColorById[fallback]
	return Color3.fromHex(color.Hex)
end

-- A mão que segura a ferramenta (R15 ou R6) e onde a origem do modelo fica em relação a ela.
function Gear.HandOf(character: Instance): (BasePart?, CFrame)
	local hand = character:FindFirstChild("RightHand")
	if hand and hand:IsA("BasePart") then
		return hand, CFrame.new(0, -0.1, -0.1)
	end
	local arm = character:FindFirstChild("Right Arm")
	if arm and arm:IsA("BasePart") then
		return arm, CFrame.new(0, -1, -0.1)
	end
	return nil, CFrame.identity
end

function Gear.TorsoOf(character: Instance): BasePart?
	local torso = character:FindFirstChild("UpperTorso") or character:FindFirstChild("Torso")
	return if torso and torso:IsA("BasePart") then torso else nil
end

-- O centro da mochila encostada nas costas.
function Gear.PackOrigin(torso: BasePart): CFrame
	return torso.CFrame * CFrame.new(0, 0, torso.Size.Z / 2 + TANK.Depth / 2)
end

-- A ferramenta de captura, com a mão em `origin` (frente = -Z). Tem uma peça invisível "Muzzle".
function Gear.Tool(toolId: string, colorId: string, origin: CFrame): Model
	local layout = GearLayout.Tools[toolId] or GearLayout.Tools[Loadout.Default.Tool]
	local main = colorOf(colorId, Loadout.Default.ToolColor)
	local model = Instance.new("Model")
	model.Name = Gear.ToolName
	for _, spec in layout.Parts do
		build(model, spec, main, origin)
	end
	local muzzle = newPart(Gear.MuzzleName, model)
	muzzle.Size = Vector3.one * 0.1
	muzzle.Transparency = 1
	muzzle.CFrame = origin * CFrame.new(layout.Muzzle[1], layout.Muzzle[2], layout.Muzzle[3])
	return model
end

-- A mochila, com o centro do vidro em `origin`; `balls` são as cores das raridades dentro dela.
function Gear.Pack(
	packId: string,
	colorId: string,
	origin: CFrame,
	balls: { Color3 },
	capacity: number
): Model
	local layout = GearLayout.Packs[packId] or GearLayout.Packs[Loadout.Default.Pack]
	local main = colorOf(colorId, Loadout.Default.PackColor)
	local model = Instance.new("Model")
	for _, spec in layout.Parts do
		build(model, spec, main, origin)
	end
	for index, color in balls do
		local x, y = BackpackLogic.BallOffset(index, capacity, TANK.Columns, TANK.BallStep)
		local ball = newPart("Alien", model)
		ball.Shape = Enum.PartType.Ball
		ball.Size = Vector3.one * TANK.BallSize
		ball.Material = Enum.Material.SmoothPlastic
		ball.Color = color
		ball.CFrame = origin * CFrame.new(x, y, 0)
	end
	return model
end

-- Uma figura de item (Logic/GearLayout.Figures) com o meio em `origin`; `color` troca a dela.
function Gear.Figure(figureId: string, origin: CFrame, color: Color3?): Model
	local figure = GearLayout.Figures[figureId]
	local model = Instance.new("Model")
	for _, spec in figure.Parts do
		build(model, spec, color or Color3.fromHex(figure.Color), origin)
	end
	return model
end

Gear.WatchName = "Watch"

local WATCH_COLORS: { [string]: Color3 } = {
	Ink = Color3.fromHex("#0E1016"),
	Shell = Color3.fromHex("#ECF2F7"),
	Warn = Color3.fromHex("#FFCD28"),
}

-- O brilho do relógio na cor escolhida: a tela, o holograma e o feixe.
function Gear.WatchGlow(colorId: any): Color3
	local id = if type(colorId) == "string" then colorId else Loadout.Default.WatchColor
	return colorOf(id, Loadout.Default.WatchColor):Lerp(Color3.new(1, 1, 1), 0.35)
end

-- O antebraço esquerdo (R15) ou a metade de baixo do braço (R6): a peça, o comprimento e o meio.
function Gear.ForearmOf(character: Instance): (BasePart?, number, number)
	local lower = character:FindFirstChild("LeftLowerArm")
	if lower and lower:IsA("BasePart") then
		return lower, lower.Size.Y, 0
	end
	local arm = character:FindFirstChild("Left Arm")
	if arm and arm:IsA("BasePart") then
		return arm, arm.Size.Y / 2, -arm.Size.Y / 4
	end
	return nil, 0, 0
end

-- O relógio para um antebraço de tamanho `arm` (largura, comprimento, fundo) centrado em `origin`.
function Gear.Watch(styleId: any, colorId: any, arm: Vector3, origin: CFrame): Model
	local style = if type(styleId) == "string" then styleId else Loadout.Default.Watch
	local id = if type(colorId) == "string" then colorId else Loadout.Default.WatchColor
	local main = colorOf(id, Loadout.Default.WatchColor)
	local model = Instance.new("Model")
	model.Name = Gear.WatchName
	for _, spec in WatchLayout.Pieces(arm.X, arm.Y, arm.Z, style) do
		local part = newPart(spec.Name, model)
		if spec.Shape == "Ball" then
			part.Shape = Enum.PartType.Ball
		elseif spec.Shape == "Disc" then
			part.Shape = Enum.PartType.Cylinder
		end
		part.Size = Vector3.new(spec.Size[1], spec.Size[2], spec.Size[3])
		part.CFrame = origin * CFrame.new(spec.Offset[1], spec.Offset[2], spec.Offset[3])
		if spec.Role == "Main" then
			part.Color = main
			part.Material = Enum.Material.SmoothPlastic
		elseif spec.Role == "Glow" then
			part.Color = Gear.WatchGlow(id)
			part.Material = Enum.Material.Neon
		else
			part.Color = WATCH_COLORS[spec.Role]
			part.Material = Enum.Material.SmoothPlastic
		end
	end
	return model
end

-- Acessório de costas do avatar taparia a mochila e as bolinhas dos aliens: fica invisível.
function Gear.HideBackAccessory(item: Instance)
	if not item:IsA("Accessory") then
		return
	end
	local handle = item:FindFirstChild("Handle")
	local back = item.AccessoryType == Enum.AccessoryType.Back
		or (handle ~= nil and handle:FindFirstChild("BodyBackAttachment") ~= nil)
	if not back then
		return
	end
	for _, piece in item:GetDescendants() do
		if piece:IsA("BasePart") or piece:IsA("Decal") then
			(piece :: any).Transparency = 1
		end
	end
end

-- Solda o modelo a uma parte do corpo, mantendo cada peça onde foi montada em relação a `origin`.
function Gear.Weld(model: Model, body: BasePart, origin: CFrame)
	local inBody = body.CFrame:ToObjectSpace(origin)
	for _, part in model:GetChildren() do
		if part:IsA("BasePart") then
			local weld = Instance.new("Weld")
			weld.Part0 = body
			weld.Part1 = part
			weld.C0 = inBody * origin:ToObjectSpace(part.CFrame)
			weld.Parent = part
			part.Anchored = false
		end
	end
end

return Gear
