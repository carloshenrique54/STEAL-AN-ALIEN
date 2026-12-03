--!strict
-- Liga a geometria dos botões de toque (Logic/TouchLayout) ao tamanho atual da tela.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local TouchLayout = require(ReplicatedStorage.Shared.Logic.TouchLayout)

local TouchSlots = {}

-- Chama agora e sempre que a tela mudar de tamanho (ex.: girar o aparelho).
function TouchSlots.Observe(callback: (layout: TouchLayout.Layout) -> ())
	local camera = Workspace.CurrentCamera :: Camera
	local function apply()
		local size = camera.ViewportSize
		callback(TouchLayout.Compute(size.X, size.Y))
	end
	camera:GetPropertyChangedSignal("ViewportSize"):Connect(apply)
	apply()
end

-- Para usar com AnchorPoint (1, 1).
function TouchSlots.Position(slot: TouchLayout.Slot): UDim2
	return UDim2.new(1, -slot.Right, 1, -slot.Bottom)
end

function TouchSlots.Size(slot: TouchLayout.Slot): UDim2
	return UDim2.fromOffset(slot.Width, slot.Height)
end

return TouchSlots
