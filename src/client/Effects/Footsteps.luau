--!strict
-- Pegadas dos caçadores no lugar do som de passos do Roblox: areia lá fora, batida seca dentro dos
-- laboratórios. Quem diz a hora do passo é a animação (HunterAnimationController).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Config = require(ReplicatedStorage.Shared.Config.Footsteps)
local Audio = require(script.Parent.Parent.State.Audio)

type Feet = { Sounds: { [string]: Sound }, Last: number }

local feet: { [BasePart]: Feet } = {}

local Footsteps = {}

local function chosen(): Config.Set
	local index = Config.Chosen
	if RunService:IsStudio() then
		local debug = Players.LocalPlayer:GetAttribute("DebugFootsteps")
		if type(debug) == "number" then
			index = debug
		end
	end
	return Config.Sand[index] or Config.Sand[Config.Chosen]
end

-- O passo do próprio Roblox fica mudo neste personagem.
function Footsteps.Mute(root: BasePart)
	local function hush(sound: Instance)
		if sound:IsA("Sound") and sound.Name == "Running" then
			sound.Volume = 0
			sound:GetPropertyChangedSignal("Volume"):Connect(function()
				sound.Volume = 0
			end)
		end
	end
	for _, child in root:GetChildren() do
		hush(child)
	end
	root.ChildAdded:Connect(hush)
end

local function indoors(character: Model, root: BasePart): boolean
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = { character }
	local hit = Workspace:Raycast(root.Position, Vector3.new(0, -8, 0), params)
	return hit ~= nil and hit.Instance:FindFirstAncestor("Base") ~= nil
end

local function soundFor(root: BasePart, id: string): Sound
	local known = feet[root]
	if not known then
		local new: Feet = { Sounds = {}, Last = 0 }
		known = new
		feet[root] = new
		root.Destroying:Connect(function()
			feet[root] = nil
		end)
	end
	local record = known :: Feet
	local sound = record.Sounds[id]
	if not sound then
		local new = Instance.new("Sound")
		new.Name = "Footstep"
		new.SoundId = id
		new.RollOffMinDistance = 8
		new.RollOffMaxDistance = Config.MaxDistance
		Audio.Add(new)
		new.Parent = root
		record.Sounds[id] = new
		return new
	end
	return sound
end

function Footsteps.Step(character: Model, root: BasePart, running: boolean)
	local camera = Workspace.CurrentCamera
	if not camera or (camera.CFrame.Position - root.Position).Magnitude > Config.MaxDistance then
		return
	end
	local set = if indoors(character, root) then Config.Floor else chosen()
	local record = feet[root]
	local turn = if record then record.Last % #set.Ids + 1 else 1
	local sound = soundFor(root, set.Ids[turn])
	local now = feet[root]
	if now then
		now.Last = turn
	end
	sound.Volume = set.Volume * (if running then Config.RunVolume else 1)
	sound.PlaybackSpeed = set.Pitch + (math.random() - 0.5) * 2 * Config.PitchJitter
	sound.TimePosition = 0
	sound:Play()
end

return Footsteps
