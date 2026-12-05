--!strict
-- Montinho de areia que esconde um alien: um monte de facetas (Config/Map.Mound) com uns torrões
-- em volta. Devolve a peça invisível que representa o esconderijo (a que o Detector treme e o
-- tutorial aponta); as facetas são filhas dela.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Map = require(ReplicatedStorage.Shared.Config.Map)
local Relief = require(ReplicatedStorage.Shared.Logic.Relief)
local Ground = require(ReplicatedStorage.Shared.Util.Ground)
local Triangles = require(ReplicatedStorage.Shared.Visual.Triangles)

local SandPile = {}

-- `base` = centro do monte, na altura do chão ali.
function SandPile.Build(base: Vector3, seed: number): Part
	local config = Map.Mound
	local rock = Instance.new("Part")
	rock.Anchored = true
	rock.Size = Vector3.new(config.Radius * 1.4, config.Height, config.Radius * 1.4)
	rock.CFrame = CFrame.new(base + Vector3.new(0, config.Height / 2, 0))
	rock.Transparency = 1
	rock.CanCollide = false
	rock.CanQuery = false
	rock.CanTouch = false

	local center = Ground.Height(base.X, base.Z)
	local triangles = Relief.Heap({
		Group = "Sand",
		X = 0,
		Z = 0,
		Radius = config.Radius,
		Height = config.Height,
		Bottom = config.Bottom,
		Sides = config.Sides,
		Jitter = config.Jitter,
		Lean = config.Lean,
		Seed = seed,
		Layers = config.Layers,
		Color = config.Color,
		TopColor = config.TopColor,
	})
	-- A borda acompanha o chão: num declive o monte não fica com um lado no ar. Os triângulos
	-- dividem os cantos, e cada canto da borda é ajustado uma vez só.
	local settled: { [Relief.Vertex]: boolean } = {}
	for _, triangle in triangles do
		for _, vertex in { triangle.A, triangle.B, triangle.C } do
			if not settled[vertex] and vertex.Y == config.Bottom then
				settled[vertex] = true
				vertex.Y = config.Bottom + Ground.Height(base.X + vertex.X, base.Z + vertex.Z) - center
			end
		end
	end
	for _, triangle in triangles do
		Triangles.Build(rock, triangle, base, true)
	end

	local clumps = config.Clumps
	local random = Random.new(seed)
	for index = 1, clumps.Count do
		local angle = (index + random:NextNumber(-0.35, 0.35)) / clumps.Count * 2 * math.pi
		local distance = clumps.Distance * random:NextNumber(0.85, 1.2)
		local size = random:NextNumber(clumps.MinSize, clumps.MaxSize)
		local x, z = base.X + math.cos(angle) * distance, base.Z + math.sin(angle) * distance
		local clump = Instance.new("Part")
		clump.Name = "Clump"
		clump.Anchored = true
		clump.CanCollide = false
		clump.CanQuery = false
		clump.CanTouch = false
		clump.CastShadow = false
		clump.Material = Enum.Material.Sand
		clump.Color = Color3.fromHex(if index % 2 == 0 then config.Color else config.TopColor)
		clump.Size = Vector3.new(size, size * 0.7, size * 0.85)
		clump.CFrame = CFrame.new(x, base.Y - center + Ground.Height(x, z) + size * 0.15, z)
			* CFrame.Angles(
				random:NextNumber(-0.5, 0.5),
				random:NextNumber(0, 2 * math.pi),
				random:NextNumber(-0.5, 0.5)
			)
		clump.Parent = rock
	end
	return rock
end

return SandPile
