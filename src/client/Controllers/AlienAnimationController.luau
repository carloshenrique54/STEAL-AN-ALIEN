--!strict
-- Anima os corpos dos aliens (marca AlienRig), só no cliente e só perto da câmera: respiração,
-- pulos, piscadas e o balanço de cada peça, segundo Logic/AlienAnimation.

local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local AlienAnimation = require(ReplicatedStorage.Shared.Logic.AlienAnimation)
local AlienAct = require(script.Parent.Parent.State.AlienAct)
local InstanceMemory = require(ReplicatedStorage.Shared.Util.InstanceMemory)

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
-- Tamanho original dos olhos em malha, que piscam mudando de altura.
local restSizes: { [BasePart]: Vector3 } = {}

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

local function show(part: BasePart, visible: boolean)
	local rest = part:GetAttribute("Opacity")
	local transparency = if not visible then 1 elseif type(rest) == "number" then rest else 0
	if part.Transparency ~= transparency then
		part.Transparency = transparency
	end
end

local function resize(part: BasePart, scale: Vector3)
	local rest = restSizes[part]
	if not rest then
		rest = part.Size
		restSizes[part] = rest
		InstanceMemory.Watch(restSizes, part)
	end
	local size = rest * scale
	if (part.Size - size).Magnitude > 0.012 then
		part.Size = size
	end
end

local function blink(limb: Limb, open: number)
	if limb.Mesh then
		limb.Mesh.Scale = Vector3.new(1, open, 1)
		return
	end
	resize(limb.Part, Vector3.new(1, open, 1))
end

local function animate(body: BasePart, rig: Rig, now: number, dt: number)
	local mesh = body:FindFirstChildOfClass("SpecialMesh")
	local family = body:GetAttribute("Family")
	local scale = body:GetAttribute("BodyScale")
	local lift = body:GetAttribute("Lift")
	local meshed = body:GetAttribute("Meshed") == true
	if type(family) ~= "string" then
		return
	end
	if not meshed and (not mesh or typeof(scale) ~= "Vector3" or type(lift) ~= "number") then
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
	local act = AlienAct.Get(body)
	local extra = if act then act.Stretch else 0
	local stretch = Vector3.new(pose.ScaleX - extra / 2, pose.ScaleY + extra, pose.ScaleZ - extra / 2)
	local center = Vector3.zero
	local rise = Vector3.new(0, pose.Rise * radius, 0)
	local sway = CFrame.identity
	if meshed then
		-- Malha não achata sem trocar de tamanho: em vez disso o alien inteiro balança nos pés.
		local lean = stretch.Y - 1
		local foot = CFrame.new(0, -radius, 0)
		sway = CFrame.new(rise) * foot * CFrame.Angles(lean * 0.7, 0, lean * 0.5) * foot:Inverse()
	elseif mesh then
		center = Vector3.new(0, (lift :: number) * radius, 0)
		mesh.Scale = (scale :: Vector3) * stretch
		mesh.Offset = center + rise
	end

	local open = AlienAnimation.EyeOpen(mood, time)
	local sleeper = body:GetAttribute("Sleeper") == true
	local harpooned = body:GetAttribute("ClaimedAt") ~= nil
	local noise = body:GetAttribute("Noise")
	local level: number? = if type(noise) == "number" then noise else nil
	local awake = sleeper and AlienAnimation.Awake(mood, harpooned, level)
	local bubble = AlienAnimation.Bubble(time, harpooned, level)
	local blown = not awake
	if act then
		if act.Awake ~= nil then
			awake = act.Awake
			blown = not awake
		end
		if act.Eyes then
			open = act.Eyes
		end
		if act.Bubble then
			blown = act.Bubble > 0
			bubble = { Scale = math.max(act.Bubble, 0.05), Shake = 0 }
		end
	end
	for _, limb in rig.Limbs do
		local part = limb.Part
		local kind = part.Name
		local index = part:GetAttribute("Index")
		local side = part:GetAttribute("Side")
		if type(index) ~= "number" or type(side) ~= "number" then
			continue
		end
		local move = AlienAnimation.Joint(family, kind, index, side, mood, time)
		local swing = CFrame.new(Vector3.new(move.X, move.Y, move.Z) * radius)
			* CFrame.Angles(math.rad(move.Pitch), math.rad(move.Yaw), math.rad(move.Roll))
		local joint = limb.Joint
		if sleeper then
			if kind == "Eye" or kind == "Pupil" then
				show(part, awake)
			elseif kind == "Shut" then
				show(part, not awake)
			elseif kind == "Bubble" then
				show(part, blown)
				resize(part, Vector3.one * bubble.Scale)
				-- Cresce para fora do rosto, em volta do centro da bolha.
				local offset = joint.C1:Inverse().Position
				local grow = offset * (bubble.Scale - 1)
					+ Vector3.new(bubble.Shake, 0, -(bubble.Scale - 1) * 0.28) * radius
				swing = CFrame.new(grow)
			end
		end
		if meshed then
			joint.Transform = joint.C0:Inverse() * sway * joint.C0 * swing
		else
			-- A junta acompanha o corpo achatando e pulando.
			local follow = (joint.C0.Position - center) * (stretch - Vector3.one) + rise
			joint.Transform = CFrame.new(follow) * swing
		end
		if kind == "Eye" or kind == "Pupil" or kind == "Shine" then
			blink(limb, open)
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
