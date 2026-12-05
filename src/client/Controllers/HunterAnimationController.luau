--!strict
-- Parado, andar e correr do caçador (Logic/HunterMoves), em todos os personagens R15, em cada
-- tela. Pulo, queda, escalada, assento, tombo e danças continuam os do Roblox.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Config = require(ReplicatedStorage.Shared.Config.HunterMoves)
local HunterMoves = require(ReplicatedStorage.Shared.Logic.HunterMoves)
local Gear = require(ReplicatedStorage.Shared.Visual.Gear)
local Footsteps = require(script.Parent.Parent.Effects.Footsteps)
local PoseLayers = require(script.Parent.Parent.Effects.PoseLayers)
local PullState = require(script.Parent.Parent.State.PullState)

local JOINTS: { [string]: string } = {
	LowerTorso = "Root",
	UpperTorso = "Waist",
	Head = "Neck",
	RightUpperArm = "RightShoulder",
	RightLowerArm = "RightElbow",
	RightHand = "RightWrist",
	LeftUpperArm = "LeftShoulder",
	LeftLowerArm = "LeftElbow",
	LeftHand = "LeftWrist",
	RightUpperLeg = "RightHip",
	RightLowerLeg = "RightKnee",
	RightFoot = "RightAnkle",
	LeftUpperLeg = "LeftHip",
	LeftLowerLeg = "LeftKnee",
	LeftFoot = "LeftAnkle",
}

-- Prioridades de emote e de ação. Comparar por número não serve: Core, a do andar e do parado do
-- Roblox, vale 1000, acima de todas.
local ACTIONS: { [Enum.AnimationPriority]: boolean } = {
	[Enum.AnimationPriority.Action] = true,
	[Enum.AnimationPriority.Action2] = true,
	[Enum.AnimationPriority.Action3] = true,
	[Enum.AnimationPriority.Action4] = true,
}

-- Pastas do script Animate do Roblox cujas animações não são cobertas.
local EMOTES = { "dance", "dance2", "dance3", "wave", "point", "laugh", "cheer" }

local GROUNDED: { [Enum.HumanoidStateType]: boolean } = {
	[Enum.HumanoidStateType.Running] = true,
	[Enum.HumanoidStateType.RunningNoPhysics] = true,
	[Enum.HumanoidStateType.Landed] = true,
	[Enum.HumanoidStateType.None] = true,
}

type Mover = {
	Character: Model,
	Weight: number,
	Speed: number,
	Phase: number,
	Time: number,
	-- Momento da caçada em curso: qual, há quanto tempo e a passagem desde a pose anterior.
	Act: HunterMoves.ActName?,
	ActAt: number,
	Elapsed: number,
	Fade: number,
	From: HunterMoves.Pose?,
	Last: HunterMoves.Pose?,
}

local movers: { [Player]: Mover } = {}

local function isEmoting(character: Model, humanoid: Humanoid): boolean
	local animate = character:FindFirstChild("Animate")
	local animator = humanoid:FindFirstChildOfClass("Animator")
	if not animator then
		return false
	end
	for _, track in animator:GetPlayingAnimationTracks() do
		-- Emotes do catálogo tocam acima do andar e do parado.
		if ACTIONS[track.Priority] and track.WeightTarget > 0 then
			return true
		end
		local animation = track.Animation
		if not animate or not animation or track.WeightTarget <= 0 then
			continue
		end
		for _, name in EMOTES do
			local folder = animate:FindFirstChild(name)
			if not folder then
				continue
			end
			for _, option in folder:GetChildren() do
				if option:IsA("Animation") and option.AnimationId == animation.AnimationId then
					return true
				end
			end
		end
	end
	return false
end

local function isArmed(player: Player, character: Model): boolean
	return character:FindFirstChild(Gear.ToolName) ~= nil
		and player:GetAttribute("CarryingFrom") == nil
		and player:GetAttribute("ToolStowed") ~= true
end

local function moverOf(player: Player, character: Model): Mover
	local known = movers[player]
	if known and known.Character == character then
		return known
	end
	-- Cada um começa num ponto do ciclo, para ninguém se mexer em coro.
	local mover: Mover = {
		Character = character,
		Weight = 0,
		Speed = 0,
		Phase = 0,
		Time = math.random() * 10,
		Act = nil,
		ActAt = 0,
		Elapsed = 0,
		Fade = 1,
		From = nil,
		Last = nil,
	}
	movers[player] = mover
	local root = character:FindFirstChild("HumanoidRootPart")
	if root and root:IsA("BasePart") then
		Footsteps.Mute(root)
	end
	return mover
end

-- Põe o momento da caçada (atributos HuntAct e HuntActAt) sobre a pose de parado e andar.
local function withAct(
	player: Player,
	mover: Mover,
	base: HunterMoves.Pose,
	walk: number,
	free: boolean,
	delta: number
): HunterMoves.Pose
	local name = player:GetAttribute("HuntAct")
	local at = player:GetAttribute("HuntActAt")
	if type(name) == "string" and type(at) == "number" and at ~= mover.ActAt then
		mover.ActAt = at
		local age = Workspace:GetServerTimeNow() - at
		-- Quem chega depois não revê um momento antigo (o puxão, se ainda dura, vale).
		local fresh = age < 3 or (name == "Pull" and age < Config.PullMaxSeconds)
		mover.Act = if fresh then name :: any else nil
		mover.Elapsed = 0
		mover.From = mover.Last
		mover.Fade = 0
	else
		mover.Elapsed += delta
	end
	mover.Fade = math.min(1, mover.Fade + delta / Config.ActInSeconds)

	local pose = base
	local act = mover.Act
	if act and free then
		local jerk = player == Players.LocalPlayer and PullState.IsJerking()
		pose = HunterMoves.Act(Config, base, act :: any, mover.Elapsed, walk, jerk)
	end
	local from = mover.From
	if from and mover.Fade < 1 then
		pose = HunterMoves.Mix(from, pose, mover.Fade)
	end
	mover.Last = pose
	return pose
end

local function update(player: Player, delta: number)
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if
		not character
		or not humanoid
		or humanoid.RigType ~= Enum.HumanoidRigType.R15
		or not root
		or not root:IsA("BasePart")
	then
		movers[player] = nil
		return
	end
	local current = moverOf(player, character)

	local velocity = root.AssemblyLinearVelocity
	local speed = Vector2.new(velocity.X, velocity.Z).Magnitude
	current.Speed += (speed - current.Speed) * math.min(1, delta / Config.SpeedSeconds)
	local before = current.Phase
	current.Phase = HunterMoves.Advance(Config, before, current.Speed, delta)
	current.Time += delta

	local covers = humanoid.Health > 0
		and not humanoid.PlatformStand
		and GROUNDED[humanoid:GetState()] == true
		and math.abs(velocity.Y) < Config.AirSpeed
		and not isEmoting(character, humanoid)
	local step = delta / Config.BlendSeconds
	current.Weight = math.clamp(current.Weight + (if covers then step else -step), 0, 1)
	local walk, run = HunterMoves.Weights(Config, current.Speed)
	if covers and walk > 0.5 and HunterMoves.Stepped(before, current.Phase) then
		Footsteps.Step(character, root, run > 0.5)
	end
	-- Com o relógio aberto os braços são dele.
	local armed = isArmed(player, character)
	local base = HunterMoves.Sample(Config, current.Speed, current.Phase, current.Time, armed)
	local free = armed and player:GetAttribute("WatchOpen") ~= true
	local pose = withAct(player, current, base, walk, free, delta)
	if current.Weight <= 0 then
		return
	end

	local rise = HunterMoves.Offset(pose) * humanoid.HipHeight / Config.HipHeight
	for partName, jointName in JOINTS do
		local joint = PoseLayers.Joint(character, partName, jointName)
		local angles = pose.Joints[partName]
		if joint and angles then
			local target = CFrame.Angles(math.rad(angles[1]), math.rad(angles[2]), math.rad(angles[3]))
			if partName == "LowerTorso" then
				target += Vector3.new(0, rise, 0)
			end
			joint.Transform = joint.Transform:Lerp(target, current.Weight)
		end
	end
end

local HunterAnimationController = {}

function HunterAnimationController:Start()
	PoseLayers.Add(1, function(delta: number)
		for _, player in Players:GetPlayers() do
			update(player, delta)
		end
	end)
	Players.PlayerRemoving:Connect(function(player)
		movers[player] = nil
	end)
end

return HunterAnimationController
