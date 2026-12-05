--!strict
-- Poses postas por cima das animações do Roblox, quadro a quadro, nas juntas dos personagens. As
-- camadas rodam numa ordem fixa: a de número maior vence.

local RunService = game:GetService("RunService")
local InstanceMemory = require(game:GetService("ReplicatedStorage").Shared.Util.InstanceMemory)

type Layer = { Order: number, Step: (delta: number) -> () }

local layers: { Layer } = {}
local connected = false

local PoseLayers = {}

-- O avatar pode ter Motor6D ou as juntas novas (AnimationConstraint); as duas têm Transform.
function PoseLayers.Joint(character: Instance, partName: string, jointName: string): any
	local part = character:FindFirstChild(partName)
	local joint = part and part:FindFirstChild(jointName)
	if joint and (joint:IsA("Motor6D") or joint:IsA("AnimationConstraint")) then
		return joint
	end
	return nil
end

local nudged: { [any]: { Base: CFrame, Written: CFrame } } = {}

-- Soma `offset` à pose que a animação pôs na junta. Se ninguém a reescreveu desde o último quadro,
-- parte da mesma base, para a soma não acumular.
function PoseLayers.Nudge(joint: any, offset: CFrame)
	local known = nudged[joint]
	local base: CFrame = if known and joint.Transform == known.Written then known.Base else joint.Transform
	joint.Transform = base * offset
	nudged[joint] = { Base = base, Written = joint.Transform }
	InstanceMemory.Watch(nudged, joint)
end

function PoseLayers.Add(order: number, step: (delta: number) -> ())
	table.insert(layers, { Order = order, Step = step })
	table.sort(layers, function(a, b)
		return a.Order < b.Order
	end)
	if connected then
		return
	end
	connected = true
	RunService.PreSimulation:Connect(function(delta: number)
		for _, layer in layers do
			layer.Step(delta)
		end
	end)
end

return PoseLayers
