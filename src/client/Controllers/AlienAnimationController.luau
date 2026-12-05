--!strict
-- Anima os corpos dos aliens (marca AlienRig), só no cliente e só perto da câmera: respiração,
-- pulos, piscadas e o balanço de cada peça, segundo Logic/AlienAnimation.

local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local AlienAnimation = require(ReplicatedStorage.Shared.Logic.AlienAnimation)

local TAG = "AlienRig"
local MAX_DISTANCE = 110
-- Acima disto, em studs por segundo, o alien solto está andando.
local MOVE_SPEED = 1.5

type Limb = {
	Joint: Motor6D,
	Part: BasePart,
	Mesh: SpecialMesh?,
}

type Rig = {
	Limbs: { Limb },
	Dirty: boolean,
	Phase: number,
	Last: Vector3,
	Speed: number,
	Connections: { RBXScriptConnection },
}

local AlienAnimationController = {}

local rigs: { [BasePart]: Rig } = {}

local function register(instance: Instance)
	if not instance:IsA("BasePart") or rigs[instance] then
		return
	end
	local position = instance.Position
	local rig: Rig = {
		Limbs = {},
		Dirty = true,
		-- Pela posição: o alien do tubo é refeito a cada quadro da roleta e não perde o compasso.
		Phase = (position.X * 0.37 + position.Z * 0.71) % 20,
		Last = position,
		Speed = 0,
		Connections = {},
	}
	local function dirty()
		rig.Dirty = true
	end
	table.insert(rig.Connections, instance.DescendantAdded:Connect(dirty))
	table.insert(rig.Connections, instance.DescendantRemoving:Connect(dirty))
	rigs[instance] = rig
end

local function unregister(instance: Instance)
	local rig = rigs[instance :: BasePart]
	if not rig then
		return
	end
	for _, connection in rig.Connections do
		connection:Disconnect()
	end
	rigs[instance :: BasePart] = nil
end

local function collect(body: BasePart, rig: Rig)
	table.clear(rig.Limbs)
	for _, part in body:GetChildren() do
		local joint = part:FindFirstChildOfClass("Motor6D")
		if part:IsA("BasePart") and joint then
			table.insert(rig.Limbs, {
				Joint = joint,
				Part = part,
				Mesh = part:FindFirstChildOfClass("SpecialMesh"),
			})
		end
	end
	rig.Dirty = false
end

local function moodOf(body: BasePart, rig: Rig): AlienAnimation.Mood
	local parent = body.Parent
	local mood: AlienAnimation.Mood = "Idle"
	if parent and parent.Name == "StolenAlien" then
		mood = "Struggle"
	elseif body.Name == "TubeAlien" then
		if body:GetAttribute("Landed") ~= true then
			mood = "Struggle"
		end
	elseif body:GetAttribute("Behavior") ~= nil then
		if body:GetAttribute("ClaimedAt") ~= nil then
			mood = "Struggle"
		elseif rig.Speed > MOVE_SPEED then
			mood = "Move"
		end
	end
	return mood
end

local function animate(body: BasePart, rig: Rig, now: number, dt: number)
	local mesh = body:FindFirstChildOfClass("SpecialMesh")
	local family = body:GetAttribute("Family")
	local scale = body:GetAttribute("BodyScale")
	local lift = body:GetAttribute("Lift")
	if not mesh or type(family) ~= "string" or typeof(scale) ~= "Vector3" or type(lift) ~= "number" then
		return
	end
	if rig.Dirty then
		collect(body, rig)
	end

	local position = body.Position
	local moved = (position - rig.Last) * Vector3.new(1, 0, 1)
	rig.Last = position
	if dt > 0 then
		rig.Speed += (moved.Magnitude / dt - rig.Speed) * math.min(1, dt * 8)
	end

	-- O verificador alarga os literais devolvidos por moodOf para string.
	local mood: AlienAnimation.Mood = moodOf(body, rig) :: any
	local time = now + rig.Phase
	local radius = body.Size.Y / 2
	local pose = AlienAnimation.Body(family, mood, time)
	local stretch = Vector3.new(pose.ScaleX, pose.ScaleY, pose.ScaleZ)
	local center = Vector3.new(0, lift * radius, 0)
	local rise = Vector3.new(0, pose.Rise * radius, 0)
	mesh.Scale = scale * stretch
	mesh.Offset = center + rise

	local open = AlienAnimation.EyeOpen(mood, time)
	for _, limb in rig.Limbs do
		local part = limb.Part
		local kind = part.Name
		local index = part:GetAttribute("Index")
		local side = part:GetAttribute("Side")
		if type(index) ~= "number" or type(side) ~= "number" then
			continue
		end
		local move = AlienAnimation.Joint(family, kind, index, side, mood, time)
		-- A junta acompanha o corpo achatando e pulando.
		local pivot = limb.Joint.C0.Position
		local follow = (pivot - center) * (stretch - Vector3.one) + rise
		limb.Joint.Transform = CFrame.new(follow + Vector3.new(move.X, move.Y, move.Z) * radius)
			* CFrame.Angles(math.rad(move.Pitch), math.rad(move.Yaw), math.rad(move.Roll))
		if limb.Mesh and (kind == "Eye" or kind == "Pupil" or kind == "Shine") then
			limb.Mesh.Scale = Vector3.new(1, open, 1)
		end
	end
end

function AlienAnimationController:Start()
	CollectionService:GetInstanceAddedSignal(TAG):Connect(register)
	CollectionService:GetInstanceRemovedSignal(TAG):Connect(unregister)
	for _, instance in CollectionService:GetTagged(TAG) do
		register(instance)
	end

	RunService.PreSimulation:Connect(function(dt: number)
		local camera = Workspace.CurrentCamera
		if not camera then
			return
		end
		local eye = camera.CFrame.Position
		local now = Workspace:GetServerTimeNow() % 10000
		for body, rig in rigs do
			if body:IsDescendantOf(Workspace) and (body.Position - eye).Magnitude < MAX_DISTANCE then
				animate(body, rig, now, dt)
			end
		end
	end)
end

return AlienAnimationController
