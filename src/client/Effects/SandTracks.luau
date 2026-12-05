--!strict
-- Rastro na areia: cada passo deixa uma pegada que some aos poucos e, correndo, joga areia para o
-- alto. Quem diz a hora do passo é a animação (HunterAnimationController). Só visual, nesta tela.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Config = require(ReplicatedStorage.Shared.Config.Footsteps)
local Burst = require(script.Parent.Burst)

type Print = { Parts: { BasePart }, Born: number }

local Tracks = Config.Tracks

local prints: { Print } = {}
local nextPrint = 1
local folder: Folder? = nil
local fading = false

local SandTracks = {}

local function oval(parent: Instance): BasePart
	local part = Burst.Piece(Enum.PartType.Block, Vector3.one, Tracks.Color, Enum.Material.SmoothPlastic)
	part.Name = "Footprint"
	local mesh = Instance.new("SpecialMesh")
	mesh.MeshType = Enum.MeshType.Sphere
	mesh.Parent = part
	part.Parent = parent
	return part
end

local function fade()
	if fading then
		return
	end
	fading = true
	local waited = 0
	RunService.Heartbeat:Connect(function(delta: number)
		waited += delta
		if waited < 0.15 then
			return
		end
		waited = 0
		local now = os.clock()
		for _, mark in prints do
			local past = math.clamp((now - mark.Born - Tracks.HoldSeconds) / Tracks.FadeSeconds, 0, 1)
			local alpha = Tracks.Alpha + (1 - Tracks.Alpha) * past
			for _, part in mark.Parts do
				if part.Transparency ~= alpha then
					part.Transparency = alpha
				end
			end
		end
	end)
end

-- A próxima pegada: nova enquanto couber, depois a mais velha.
local function take(): Print
	local home = folder
	if not home then
		local made = Instance.new("Folder")
		made.Name = "Footprints"
		made.Parent = Workspace
		folder, home = made, made
	end
	local mark = prints[nextPrint]
	if not mark then
		mark = { Parts = { oval(home :: Folder), oval(home :: Folder) }, Born = 0 }
		prints[nextPrint] = mark
	end
	nextPrint = nextPrint % Tracks.Max + 1
	return mark
end

local function ground(from: Vector3): RaycastResult?
	local ignore: { Instance } = {}
	for _, player in Players:GetPlayers() do
		if player.Character then
			table.insert(ignore, player.Character)
		end
	end
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = ignore
	return Workspace:Raycast(from + Vector3.new(0, 3, 0), Vector3.new(0, -9, 0), params)
end

-- O pé que está pisando: o que vai à frente.
local function landing(character: Model, root: BasePart): Vector3
	local best, ahead = root.Position, math.huge
	for _, name in { "LeftFoot", "RightFoot" } do
		local foot = character:FindFirstChild(name)
		if foot and foot:IsA("BasePart") then
			local z = root.CFrame:PointToObjectSpace(foot.Position).Z
			if z < ahead then
				best, ahead = foot.Position, z
			end
		end
	end
	return best
end

function SandTracks.Step(character: Model, root: BasePart, running: boolean)
	local camera = Workspace.CurrentCamera
	if not camera or (camera.CFrame.Position - root.Position).Magnitude > Tracks.Distance then
		return
	end
	local foot = landing(character, root)
	local hit = ground(Vector3.new(foot.X, root.Position.Y, foot.Z))
	if not hit or hit.Material ~= Enum.Material.Sand then
		return
	end
	local up = hit.Normal
	local look = root.CFrame.LookVector
	local forward = (look - up * look:Dot(up))
	if forward.Magnitude < 0.1 then
		return
	end
	forward = forward.Unit
	local at = CFrame.lookAlong(hit.Position + up * Tracks.Lift, forward, up)

	local mark = take()
	mark.Born = os.clock()
	for index, part in mark.Parts do
		local shape = if index == 1 then Tracks.Sole else Tracks.Heel
		local mesh = part:FindFirstChildOfClass("SpecialMesh")
		part.Size = Vector3.new(shape.Width, 0.06, shape.Length)
		if mesh then
			mesh.Scale = Vector3.one
		end
		part.CFrame = at * CFrame.new(0, 0, shape.Offset)
		part.Transparency = Tracks.Alpha
	end
	fade()

	if running then
		local from = hit.Position - forward * 0.5
		Burst.Dust(from, Tracks.Dust, Tracks.PuffSize)
		Burst.Scatter(from + up * 0.3, Tracks.Dust, Enum.Material.Sand, Tracks.Grains, 0.24, 9, 42, 0.5)
	end
end

return SandTracks
