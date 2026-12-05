--!strict
-- As defesas das bases do lado do cliente: a porta trancada deixa de colidir para o dono (e para
-- quem já foge dali com um alien), os feixes piscam no ritmo, a lâmpada e a sirene tocam durante
-- um roubo, e cada ProximityPrompt só aparece para quem pode usá-lo. O servidor confere tudo.

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Security = require(ReplicatedStorage.Shared.Config.Security)
local Laser = require(ReplicatedStorage.Shared.Logic.Laser)
local Audio = require(script.Parent.Parent.State.Audio)
local PullState = require(script.Parent.Parent.State.PullState)
local TheftState = require(script.Parent.Parent.State.TheftState)

local PROMPT_SECONDS = 0.1
local BEEP_ID = "rbxasset://sounds/electronicpingshort.wav"
local ALARM_SECONDS = 0.5
local LAMP_ON = Color3.fromRGB(255, 40, 40)
local LAMP_OFF = Color3.fromRGB(110, 40, 40)

local RHYTHM: Laser.Rhythm = {
	OnSeconds = Security.Lasers.OnSeconds,
	OffSeconds = Security.Lasers.OffSeconds,
}

local player = Players.LocalPlayer

local SecurityController = {}

local function ownerOf(instance: Instance): number?
	local current: Instance? = instance
	while current and current ~= Workspace do
		local owner = current:GetAttribute("OwnerUserId")
		if current.Name == "Base" and type(owner) == "number" then
			return owner
		end
		current = current.Parent
	end
	return nil
end

local function updateDoor(base: Instance)
	local door = base:FindFirstChild("Door")
	local panel = door and door:FindFirstChild("Panel")
	if not door or not panel or not panel:IsA("BasePart") then
		return
	end
	local owner = base:GetAttribute("OwnerUserId")
	local locked = door:GetAttribute("Locked") == true
	local passable = owner == player.UserId or player:GetAttribute("CarryingFrom") == owner
	panel.CanCollide = locked and not passable
	panel.LocalTransparencyModifier = if locked and passable then 0.55 else 0
end

local function updateAlarm(base: Instance, clock: number)
	local door = base:FindFirstChild("Door")
	local lamp = door and door:FindFirstChild("AlarmLamp")
	if not lamp or not lamp:IsA("BasePart") then
		return
	end
	local ringing = base:GetAttribute("Alarm") == true
	local high = math.floor(clock / ALARM_SECONDS) % 2 == 0
	local lit = ringing and high
	lamp.Color = if lit then LAMP_ON else LAMP_OFF
	lamp.Material = if lit then Enum.Material.Neon else Enum.Material.SmoothPlastic

	local sound = lamp:FindFirstChild("Alarm")
	if not ringing then
		if sound then
			sound:Destroy()
		end
		return
	end
	if not sound or not sound:IsA("Sound") then
		local new = Instance.new("Sound")
		new.Name = "Alarm"
		new.SoundId = BEEP_ID
		new.Volume = 0.8
		new.RollOffMaxDistance = 140
		new.RollOffMinDistance = 12
		Audio.Add(new)
		new.Parent = lamp
		sound = new
	end
	local beep = sound :: Sound
	local speed = if high then 0.9 else 0.65
	if beep.PlaybackSpeed ~= speed then
		beep.PlaybackSpeed = speed
		beep:Play()
	end
end

local function updateLasers()
	local now = Workspace:GetServerTimeNow()
	for _, laser in CollectionService:GetTagged("SecurityLaser") do
		local phase = laser:GetAttribute("Phase")
		if type(phase) ~= "number" then
			continue
		end
		-- Aceso é sólido; logo antes de acender, um fio fraco avisa.
		local hidden = if Laser.IsOn(RHYTHM, phase, now)
			then 0
			elseif Laser.IsWarning(RHYTHM, phase, now, Security.Lasers.WarnSeconds) then 0.75
			else 1
		for _, beam in laser:GetChildren() do
			if beam:IsA("BasePart") then
				beam.LocalTransparencyModifier = hidden
			end
		end
	end
end

local function updatePrompts()
	local carrying = TheftState.IsCarrying()
	local free = player:GetAttribute("FreeChambers")
	local canSteal = not carrying and not PullState.IsActive() and type(free) == "number" and free > 0
	for _, prompt in CollectionService:GetTagged("OwnerPrompt") do
		if prompt:IsA("ProximityPrompt") then
			prompt.Enabled = ownerOf(prompt) == player.UserId
		end
	end
	for _, prompt in CollectionService:GetTagged("VisitorPrompt") do
		if prompt:IsA("ProximityPrompt") then
			local owner = ownerOf(prompt)
			prompt.Enabled = owner ~= nil and owner ~= player.UserId and canSteal
		end
	end
end

function SecurityController:Start()
	local plots = Workspace:WaitForChild("Plots")

	-- Prompts recém-chegados já nascem escondidos de quem não pode usá-los.
	for _, tag in { "OwnerPrompt", "VisitorPrompt" } do
		CollectionService:GetInstanceAddedSignal(tag):Connect(function()
			task.defer(updatePrompts)
		end)
	end

	local nextPrompts = 0
	RunService.RenderStepped:Connect(function()
		local clock = os.clock()
		for _, plot in plots:GetChildren() do
			local base = plot:FindFirstChild("Base")
			if base then
				updateDoor(base)
				updateAlarm(base, clock)
			end
		end
		updateLasers()
		if clock >= nextPrompts then
			nextPrompts = clock + PROMPT_SECONDS
			updatePrompts()
		end
	end)
end

return SecurityController
