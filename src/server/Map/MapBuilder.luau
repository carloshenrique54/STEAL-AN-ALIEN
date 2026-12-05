--!strict
-- Monta o cenário em Workspace.Scenery a partir de Config/Map (docs/MAPA.md): os Models Ground,
-- Crater, Scraps, Rim, Horizon, Hills, Dunes, Relief (chão irregular) e Wreck (a nave com o
-- facho). A abertura esconde por
-- nome o que só existe depois da queda: manter os nomes.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Map = require(ReplicatedStorage.Shared.Config.Map)
local Plots = require(ReplicatedStorage.Shared.Config.Plots)
local MapLayout = require(ReplicatedStorage.Shared.Logic.MapLayout)
local Ground = require(ReplicatedStorage.Shared.Util.Ground)
local Triangles = require(ReplicatedStorage.Shared.Visual.Triangles)

-- Cilindros do Roblox deitam no eixo X; isto os põe de pé.
local UPRIGHT = CFrame.Angles(0, 0, math.pi / 2)

local MapBuilder = {}

local function newPart(model: Model, name: string, color: string, material: Enum.Material): Part
	local part = Instance.new("Part")
	part.Name = name
	part.Anchored = true
	part.CanTouch = false
	part.Color = Color3.fromHex(color)
	part.Material = material
	part.TopSurface = Enum.SurfaceType.Smooth
	part.BottomSurface = Enum.SurfaceType.Smooth
	part.Parent = model
	return part
end

local function newModel(name: string): Model
	local model = Instance.new("Model")
	model.Name = name
	-- São poucas peças, vistas de longe: não saem com o streaming.
	model.ModelStreamingMode = Enum.ModelStreamingMode.Persistent
	return model
end

local function buildPiece(model: Model, piece: MapLayout.Piece)
	local material = (Enum.Material :: any)[piece.Material] :: Enum.Material
	local part = newPart(model, piece.Group, piece.Color, material)
	local at = CFrame.new(piece.X, Plots.GroundY + piece.Y, piece.Z) * CFrame.Angles(0, piece.Yaw, 0)
	if piece.Shape == "Disc" then
		part.Shape = Enum.PartType.Cylinder
		part.Size = Vector3.new(piece.SY, piece.SX, piece.SZ)
		part.CFrame = at * UPRIGHT
	else
		part.Size = Vector3.new(piece.SX, piece.SY, piece.SZ)
		part.CFrame = at
	end
	part.CanCollide = piece.Collide
	part.CanQuery = piece.Collide
	-- Sombra só do que tem volume e está perto de onde se anda.
	part.CastShadow = piece.Group == "Rim"
end

local function buildWreck(): Model
	local config = Map.Wreck
	local model = newModel("Wreck")
	local pose = CFrame.new(0, Plots.GroundY + config.Height, 0)
		* CFrame.Angles(math.rad(config.PitchDegrees), 0, math.rad(config.RollDegrees))

	local function disc(name: string, thickness: number, diameter: number, at: CFrame, color: string): Part
		local part = newPart(model, name, color, Enum.Material.SmoothPlastic)
		part.Shape = Enum.PartType.Cylinder
		part.Size = Vector3.new(thickness, diameter, diameter)
		part.CFrame = at * UPRIGHT
		return part
	end

	local hull = disc("Hull", config.Hull.Thickness, config.Hull.Diameter, pose, config.Hull.Color)
	hull.Material = Enum.Material.Metal
	local ring = disc("Ring", config.Ring.Thickness, config.Ring.Diameter, pose, config.Ring.Color)
	ring.Material = Enum.Material.Neon
	ring.CanCollide = false

	local dome = newPart(model, "Dome", config.Dome.Color, Enum.Material.SmoothPlastic)
	dome.Shape = Enum.PartType.Ball
	dome.Size = Vector3.one * config.Dome.Diameter
	dome.CFrame = pose * CFrame.new(0, config.Dome.Offset, 0)
	dome.Transparency = config.Dome.Transparency

	local reactor = disc(
		"Reactor",
		config.Reactor.Thickness,
		config.Reactor.Diameter,
		pose * CFrame.new(0, config.Reactor.Offset, 0),
		config.Reactor.Color
	)
	reactor.Material = Enum.Material.Neon

	-- O facho sobe reto, sem acompanhar a inclinação da nave.
	local beam = config.Beam
	local function light(name: string, diameter: number, transparency: number)
		local part = disc(
			name,
			beam.Height,
			diameter,
			CFrame.new(0, Plots.GroundY + config.Dome.Diameter / 2 + beam.Height / 2, 0),
			beam.Color
		)
		part.Material = Enum.Material.Neon
		part.Transparency = transparency
		part.CanCollide = false
		part.CanQuery = false
		part.CastShadow = false
	end
	light("Beam", beam.Diameter, beam.Transparency)
	light("Halo", beam.HaloDiameter, beam.HaloTransparency)
	return model
end

function MapBuilder.Build(): Folder
	local folder = Instance.new("Folder")
	folder.Name = "Scenery"
	local models: { [string]: Model } = {}
	local function modelFor(group: string): Model
		local model = models[group]
		if not model then
			model = newModel(group)
			models[group] = model
		end
		return model
	end
	for _, piece in MapLayout.Pieces(Map, Ground.Outline) do
		buildPiece(modelFor(piece.Group), piece)
	end
	local lift = Vector3.new(0, Plots.GroundY, 0)
	for _, triangle in MapLayout.Triangles(Map, Ground.Outline) do
		Triangles.Build(modelFor(triangle.Group), triangle, lift)
	end
	for _, swell in Ground.Swells do
		for _, triangle in swell.Triangles do
			Triangles.Build(modelFor(triangle.Group), triangle, lift, true)
		end
	end
	for _, model in models do
		model.Parent = folder
	end
	buildWreck().Parent = folder
	return folder
end

return MapBuilder
