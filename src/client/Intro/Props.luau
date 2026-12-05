--!strict
-- Os "atores" da abertura em blocos provisórios: peças locais, a Nave-Mãe, os aliens e o BIP.
-- Nada aqui colide, é consultado por raio ou vai para o servidor.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Map = require(ReplicatedStorage.Shared.Config.Map)
local Rarities = require(ReplicatedStorage.Shared.Config.Rarities)
local Species = require(ReplicatedStorage.Shared.Config.Species)
local Takeover = require(script.Parent.Takeover)
local Widgets = require(script.Parent.Parent.UI.Widgets)

local Colors = Widgets.Colors
local INK = Color3.fromRGB(20, 22, 30)
-- Cilindros do Roblox deitam no eixo X; isto os põe de pé.
local UPRIGHT = CFrame.Angles(0, 0, math.pi / 2)

local Props = {}

function Props.Part(
	parent: Instance,
	size: Vector3,
	at: CFrame,
	color: Color3,
	material: Enum.Material?
): Part
	local part = Instance.new("Part")
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.CastShadow = false
	part.Size = size
	part.CFrame = at
	part.Color = color
	part.Material = material or Enum.Material.SmoothPlastic
	part.TopSurface = Enum.SurfaceType.Smooth
	part.BottomSurface = Enum.SurfaceType.Smooth
	part.Parent = parent
	return part
end

function Props.Ball(
	parent: Instance,
	diameter: number,
	at: CFrame,
	color: Color3,
	material: Enum.Material?
): Part
	local part = Props.Part(parent, Vector3.one * diameter, at, color, material)
	part.Shape = Enum.PartType.Ball
	return part
end

-- Disco de pé: `at` é o centro, com a espessura no eixo vertical.
function Props.Disc(
	parent: Instance,
	thickness: number,
	diameter: number,
	at: CFrame,
	color: Color3,
	material: Enum.Material?
): Part
	local part = Props.Part(parent, Vector3.new(thickness, diameter, diameter), at * UPRIGHT, color, material)
	part.Shape = Enum.PartType.Cylinder
	return part
end

local function model(parent: Instance, name: string, pivot: CFrame): Model
	local new = Instance.new("Model")
	new.Name = name
	new.WorldPivot = pivot
	new.Parent = parent
	return new
end

-- Nave-Mãe: disco, aro de luz, cúpula e o reator embaixo. Soltando fogo enquanto cai. As medidas
-- são as da nave cravada no mapa (Config/Map.Wreck).
function Props.Ship(parent: Instance): (Model, ParticleEmitter)
	local ship = model(parent, "Ship", CFrame.identity)
	local config = Map.Wreck
	local hull = Props.Disc(
		ship,
		config.Hull.Thickness,
		config.Hull.Diameter,
		CFrame.identity,
		Color3.fromHex(config.Hull.Color),
		Enum.Material.Metal
	)
	Props.Disc(
		ship,
		config.Ring.Thickness,
		config.Ring.Diameter,
		CFrame.identity,
		Color3.fromHex(config.Ring.Color),
		Enum.Material.Neon
	)
	local dome = Props.Ball(
		ship,
		config.Dome.Diameter,
		CFrame.new(0, config.Dome.Offset, 0),
		Color3.fromHex(config.Dome.Color)
	)
	dome.Transparency = config.Dome.Transparency
	Props.Disc(
		ship,
		config.Reactor.Thickness,
		config.Reactor.Diameter,
		CFrame.new(0, config.Reactor.Offset, 0),
		Color3.fromHex(config.Reactor.Color),
		Enum.Material.Neon
	)

	local fire = Instance.new("ParticleEmitter")
	fire.Rate = 120
	fire.Lifetime = NumberRange.new(0.5, 1)
	fire.Speed = NumberRange.new(2, 8)
	fire.SpreadAngle = Vector2.new(180, 180)
	fire.Size = NumberSequence.new(14, 0)
	fire.LightEmission = 0.8
	fire.Color = ColorSequence.new(Color3.fromRGB(255, 220, 90), Color3.fromRGB(255, 80, 40))
	fire.Parent = hull
	return ship, fire
end

-- Fumaça esverdeada saindo de um ponto do chão.
function Props.Smoke(parent: Instance, at: Vector3): ParticleEmitter
	local base = Props.Part(parent, Vector3.new(24, 0.2, 24), CFrame.new(at), Colors.Green)
	base.Transparency = 1
	local smoke = Instance.new("ParticleEmitter")
	smoke.Rate = 0
	smoke.Lifetime = NumberRange.new(2.5, 4)
	smoke.Speed = NumberRange.new(5, 9)
	smoke.SpreadAngle = Vector2.new(35, 35)
	smoke.Size = NumberSequence.new(6, 16)
	smoke.Transparency = NumberSequence.new(0.55, 1)
	smoke.LightInfluence = 1
	smoke.Color = ColorSequence.new(Color3.fromRGB(130, 150, 130))
	smoke.Parent = base
	return smoke
end

local function bubble(parent: BasePart, content: string, offset: number): BillboardGui
	local gui = Instance.new("BillboardGui")
	gui.Size = UDim2.fromOffset(180, 34)
	gui.StudsOffset = Vector3.new(0, offset, 0)
	gui.AlwaysOnTop = true
	local text = Widgets.FitLabel(gui, content, 26, Color3.fromRGB(215, 235, 255))
	text.Size = UDim2.fromScale(1, 1)
	text.TextXAlignment = Enum.TextXAlignment.Center
	text.TextStrokeTransparency = 0
	gui.Enabled = false
	gui:SetAttribute(Takeover.Attribute, true)
	gui.Parent = parent
	return gui
end

-- Alien de brinquedo com a cor da raridade: corpo, dois olhos e uma anteninha. Olha para -Z.
function Props.Alien(parent: Instance, speciesId: string): (Model, BillboardGui)
	local species = Species.ById[speciesId]
	local color = Color3.fromHex(Rarities.ById[species.Rarity].Color)
	local alien = model(parent, speciesId, CFrame.identity)
	local body = Props.Ball(alien, 4, CFrame.identity, color)
	for _, side in { -1, 1 } do
		Props.Ball(alien, 1.2, CFrame.new(side * 0.75, 0.5, -1.65), Color3.new(1, 1, 1))
		Props.Ball(alien, 0.6, CFrame.new(side * 0.75, 0.5, -2.15), INK)
	end
	Props.Part(alien, Vector3.new(0.2, 1.4, 0.2), CFrame.new(0, 2.5, 0), INK)
	Props.Ball(alien, 0.7, CFrame.new(0, 3.3, 0), Colors.Yellow, Enum.Material.Neon)
	return alien, bubble(body, "*bocejo* z z z", 4.5)
end

-- BIP, o robozinho do laboratório: uma tela com carinha que flutua. Olha para -Z.
function Props.Bip(parent: Instance): Model
	local bip = model(parent, "BIP", CFrame.identity)
	Props.Part(bip, Vector3.new(3.2, 2.4, 1.6), CFrame.identity, Color3.fromRGB(232, 240, 242))
	Props.Part(bip, Vector3.new(2.6, 1.8, 0.1), CFrame.new(0, 0, -0.82), INK)
	for _, side in { -1, 1 } do
		Props.Part(
			bip,
			Vector3.new(0.45, 0.6, 0.05),
			CFrame.new(side * 0.55, 0.25, -0.9),
			Colors.Cyan,
			Enum.Material.Neon
		)
		Props.Part(bip, Vector3.new(0.35, 1.2, 0.8), CFrame.new(side * 1.8, 0, 0), Colors.Orange)
	end
	Props.Part(bip, Vector3.new(0.9, 0.18, 0.05), CFrame.new(0, -0.45, -0.9), Colors.Cyan, Enum.Material.Neon)
	Props.Part(bip, Vector3.new(0.18, 0.9, 0.18), CFrame.new(0, 1.6, 0), INK)
	Props.Ball(bip, 0.6, CFrame.new(0, 2.2, 0), Colors.Yellow, Enum.Material.Neon)
	Props.Disc(bip, 0.25, 1.8, CFrame.new(0, -1.7, 0), Colors.Cyan, Enum.Material.Neon)
	return bip
end

return Props
