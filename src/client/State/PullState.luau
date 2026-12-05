--!strict
-- Há um puxão em andamento? O MinigameController marca; o resto da interface observa.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Signal = require(ReplicatedStorage.Shared.Util.Signal)

local changed = Signal.new() :: Signal.Signal<boolean>
local active = false
local jerking = false

local PullState = {}

function PullState.IsActive(): boolean
	return active
end

-- O alien está dando um tranco (só na tela de quem puxa; o mesmo aviso do cabo vermelho).
function PullState.IsJerking(): boolean
	return active and jerking
end

function PullState.SetJerking(value: boolean)
	jerking = value
end

function PullState.Set(value: boolean)
	if not value then
		jerking = false
	end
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
