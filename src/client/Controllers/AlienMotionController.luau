--!strict
-- Anima os aliens soltos na caçada: calcula no cliente a mesma fuga que o servidor usa para
-- validar o Arpão (Logic/Flee), a partir dos atributos que a peça do alien traz.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local FleeConfig = require(ReplicatedStorage.Shared.Config.Flee)
local Zones = require(ReplicatedStorage.Shared.Config.Zones)
local Flee = require(ReplicatedStorage.Shared.Logic.Flee)
local Shape = require(ReplicatedStorage.Shared.Logic.Shape)
local Ground = require(ReplicatedStorage.Shared.Util.Ground)
local AlienPose = require(script.Parent.Parent.State.AlienPose)

local VANISH_TRANSPARENCY = 0.85

local AlienMotionController = {}

local function readMotion(spot: Instance, alien: BasePart): Flee.Motion?
	local zoneId = spot:GetAttribute("Zone")
	local zone = if type(zoneId) == "string" then Zones.ById[zoneId] else nil
	local behavior = alien:GetAttribute("Behavior")
	local seed = alien:GetAttribute("Seed")
	local home = alien:GetAttribute("Home")
	local emergedAt = alien:GetAttribute("EmergedAt")
	local claimedAt = alien:GetAttribute("ClaimedAt")
	if
		not zone
		or type(behavior) ~= "string"
		or type(seed) ~= "number"
		or typeof(home) ~= "Vector3"
		or type(emergedAt) ~= "number"
	then
		return nil
	end
	return {
		Behavior = behavior,
		Seed = seed,
		HomeX = home.X,
		HomeY = home.Y,
		HomeZ = home.Z,
		Limits = Shape.Band(zone.Inner, zone.Outer),
		Ground = Ground.Height,
		EmergedAt = emergedAt,
		ClaimedAt = if type(claimedAt) == "number" then claimedAt else nil,
	}
end

function AlienMotionController:Start()
	local spotsFolder = Workspace:WaitForChild("HidingSpots")
	RunService.RenderStepped:Connect(function()
		local now = Workspace:GetServerTimeNow()
		for _, spot in spotsFolder:GetChildren() do
			local alien = spot:FindFirstChild("Alien")
			if alien and alien:IsA("BasePart") then
				local motion = readMotion(spot, alien)
				if motion then
					local x, y, z = Flee.Position(FleeConfig, motion, now)
					local position = Vector3.new(x, y, z)
					local vanishing = motion.ClaimedAt == nil
						and Flee.IsVanishing(FleeConfig, motion.Behavior, now - motion.EmergedAt)
					local transparency = if vanishing then VANISH_TRANSPARENCY else 0
					local pose = AlienPose.Get(alien)
					if pose then
						local posed, hidden = pose(position)
						position, transparency = posed, math.max(transparency, hidden)
					end
					alien.CFrame = CFrame.new(position)
					alien.LocalTransparencyModifier = transparency
					-- Enfeites de mutação (peças ancoradas) acompanham o corpo.
					for _, child in alien:GetChildren() do
						if child:IsA("BasePart") then
							local offset = child:GetAttribute("Local")
							if typeof(offset) == "CFrame" then
								child.CFrame = alien.CFrame * offset
								child.LocalTransparencyModifier = transparency
							end
						end
					end
				end
			end
		end
	end)
end

return AlienMotionController
