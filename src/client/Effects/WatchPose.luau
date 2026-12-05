--!strict
-- Quem está com o relógio aberto (atributo WatchOpen) levanta o braço esquerdo e olha para o
-- pulso. A pose é posta por cima da animação, quadro a quadro, em cada tela. Só R15.

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")

local Accessibility = require(script.Parent.Parent.State.Accessibility)

local BLEND_SECONDS = 0.28

type Joint = { Part: string, Name: string, Pose: CFrame }

local JOINTS: { Joint } = {
	-- Ombro para a frente e para dentro do peito.
	{
		Part = "LeftUpperArm",
		Name = "LeftShoulder",
		Pose = CFrame.Angles(0, math.rad(-30), 0) * CFrame.Angles(math.rad(35), 0, 0),
	},
	-- Cotovelo dobrado, com o antebraço girado para o relógio ficar para cima.
	{
		Part = "LeftLowerArm",
		Name = "LeftElbow",
		Pose = CFrame.Angles(math.rad(85), 0, 0) * CFrame.Angles(0, math.rad(-90), 0),
	},
	{
		Part = "Head",
		Name = "Neck",
		Pose = CFrame.Angles(0, math.rad(20), 0) * CFrame.Angles(math.rad(-24), 0, 0),
	},
}

local weights: { [Player]: number } = {}

local WatchPose = {}

-- O avatar pode ter Motor6D ou as juntas novas (AnimationConstraint); as duas têm Transform.
local function jointOf(character: Instance, spec: Joint): Instance?
	local part = character:FindFirstChild(spec.Part)
	local joint = part and part:FindFirstChild(spec.Name)
	if joint and (joint:IsA("Motor6D") or joint:IsA("AnimationConstraint")) then
		return joint
	end
	return nil
end

function WatchPose.Start()
	RunService.PreSimulation:Connect(function(delta: number)
		local step = if Accessibility.ReducedMotion() then 1 else delta / BLEND_SECONDS
		for _, player in Players:GetPlayers() do
			local open = player:GetAttribute("WatchOpen") == true
			local before = weights[player] or 0
			if not open and before == 0 then
				continue
			end
			local weight = math.clamp(before + (if open then step else -step), 0, 1)
			if weight > 0 then
				weights[player] = weight
			else
				weights[player] = nil
			end
			local character = player.Character
			if not character then
				continue
			end
			local eased = weight * weight * (3 - 2 * weight)
			for _, spec in JOINTS do
				local joint = jointOf(character, spec) :: any
				if joint then
					joint.Transform = if weight > 0
						then joint.Transform:Lerp(spec.Pose, eased)
						else CFrame.identity
				end
			end
		end
	end)
	Players.PlayerRemoving:Connect(function(player)
		weights[player] = nil
	end)
end

return WatchPose
