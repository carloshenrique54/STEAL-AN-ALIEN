--!strict
-- O jogador está no menu ou na abertura? O MenuController marca; quem desenha coisas no mundo
-- (setas do tutorial, tremor das rochas) observa e se recolhe.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Signal = require(ReplicatedStorage.Shared.Util.Signal)

local changed = Signal.new() :: Signal.Signal<boolean>
local active = false
local playingChanged = Signal.new() :: Signal.Signal<boolean>
local playing = false

local IntroState = {}

function IntroState.IsActive(): boolean
	return active
end

function IntroState.Set(value: boolean)
	if active ~= value then
		active = value
		changed:Fire(value)
	end
end

-- Chama agora e a cada mudança.
function IntroState.Observe(callback: (active: boolean) -> ())
	changed:Connect(callback)
	callback(active)
end

-- Dentro do menu, a cutscene está tocando? (Ela esconde mais do mundo que o menu.)
function IntroState.IsPlaying(): boolean
	return playing
end

function IntroState.SetPlaying(value: boolean)
	if playing ~= value then
		playing = value
		playingChanged:Fire(value)
	end
end

function IntroState.ObservePlaying(callback: (playing: boolean) -> ())
	playingChanged:Connect(callback)
	callback(playing)
end

return IntroState
