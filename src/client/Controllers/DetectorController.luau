--!strict
-- Detector: bipa cada vez mais rápido (e mais agudo) perto de um esconderijo e faz a rocha
-- tremer e soltar faíscas. Só feedback local; o alcance vem do atributo DetectorRange.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local SoundService = game:GetService("SoundService")
local Workspace = game:GetService("Workspace")

local DetectorConfig = require(ReplicatedStorage.Shared.Config.Detector)
local Detector = require(ReplicatedStorage.Shared.Logic.Detector)
local Credentials = require(script.Parent.Parent.State.Credentials)

local SHAKE_STUDS = 0.35
local BEEP_ID = "rbxasset://sounds/electronicpingshort.wav"

local DetectorController = {}

function DetectorController:Start()
	local player = Players.LocalPlayer
	local spotsFolder = Workspace:WaitForChild("HidingSpots")

	local beep = Instance.new("Sound")
	beep.SoundId = BEEP_ID
	beep.Volume = 0.5
	beep.Parent = SoundService

	local sparks = Instance.new("ParticleEmitter")
	sparks.Rate = 0
	sparks.Lifetime = NumberRange.new(0.4, 0.8)
	sparks.Speed = NumberRange.new(4, 8)
	sparks.SpreadAngle = Vector2.new(180, 180)
	sparks.Size = NumberSequence.new(0.4, 0)
	sparks.LightEmission = 1
	sparks.Color = ColorSequence.new(Color3.fromRGB(0, 229, 255))

	local shaking: BasePart? = nil
	local shakeOrigin = Vector3.zero
	local emitter: ParticleEmitter? = nil
	local nextBeep = 0

	local function stopShake()
		if shaking then
			shaking.Position = shakeOrigin
			if emitter then
				emitter.Rate = 0
			end
		end
		shaking = nil
		emitter = nil
	end

	RunService.Heartbeat:Connect(function()
		local character = player.Character
		local root = character and character:FindFirstChild("HumanoidRootPart")
		local range = player:GetAttribute("DetectorRange")
		if not (root and root:IsA("BasePart")) or type(range) ~= "number" then
			stopShake()
			return
		end

		local nearest: BasePart? = nil
		local nearestDistance = math.huge
		for _, spot in spotsFolder:GetChildren() do
			if spot:GetAttribute("State") == "Hidden" and Credentials.CanEnter(spot:GetAttribute("Zone")) then
				local rock = spot:FindFirstChild("Rock")
				if rock and rock:IsA("BasePart") then
					local base = if rock == shaking then shakeOrigin else rock.Position
					local distance = (Vector3.new(base.X, root.Position.Y, base.Z) - root.Position).Magnitude
					if distance < nearestDistance then
						nearest = rock
						nearestDistance = distance
					end
				end
			end
		end

		local interval = if nearest
			then Detector.BeepInterval(
				nearestDistance,
				range,
				DetectorConfig.SlowestBeepSeconds,
				DetectorConfig.FastestBeepSeconds
			)
			else nil
		if not nearest or not interval then
			stopShake()
			return
		end

		if nearest ~= shaking then
			stopShake()
			shaking = nearest
			shakeOrigin = nearest.Position
			local clone = sparks:Clone()
			clone.Parent = nearest
			emitter = clone
		end

		local intensity = Detector.Intensity(nearestDistance, range)
		local now = os.clock()
		if now >= nextBeep then
			beep.PlaybackSpeed = 0.8 + intensity * 1.2
			beep:Play()
			nextBeep = now + interval
		end
		local jitter = SHAKE_STUDS * intensity
		nearest.Position = shakeOrigin
			+ Vector3.new((math.random() - 0.5) * jitter, 0, (math.random() - 0.5) * jitter)
		if emitter then
			emitter.Rate = 30 * intensity
		end
	end)
end

return DetectorController
