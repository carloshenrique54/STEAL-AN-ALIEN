--!strict
-- Há um puxão em andamento? O MinigameController marca; o resto da interface observa.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Signal = require(ReplicatedStorage.Shared.Util.Signal)

local changed = Signal.new() :: Signal.Signal<boolean>
local active = false

local PullState = {}

function PullState.IsActive(): boolean
	return active
end

function PullState.Set(value: boolean)
	if active ~= value then
		active = value
		changed:Fire(value)
	end
end

-- Chama agora e a cada mudança.
function PullState.Observe(callback: (active: boolean) -> ())
	changed:Connect(callback)
	callback(active)
end

return PullState
