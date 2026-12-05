--!strict
-- Volume do jogo: todo som criado pelo jogo entra no mesmo SoundGroup. Os sons do próprio
-- Roblox (passos, etc.) seguem o volume das configurações dele.

local SoundService = game:GetService("SoundService")

local group = Instance.new("SoundGroup")
group.Name = "Jogo"
group.Volume = 1
group.Parent = SoundService

-- Canais que dá para silenciar sozinhos, dentro do volume do jogo.
local channels: { [string]: SoundGroup } = {}
for _, name in { "Capture", "Effects" } do
	local channel = Instance.new("SoundGroup")
	channel.Name = name
	channel.Volume = 1
	channel.Parent = group
	channels[name] = channel
end

local Audio = {}

-- `channel`: "Capture", "Effects" ou nenhum.
function Audio.Add(sound: Sound, channel: string?)
	sound.SoundGroup = channels[channel or ""] or group
end

function Audio.SetChannel(name: string, on: boolean)
	channels[name].Volume = if on then 1 else 0
end

-- De 0 (mudo) a 1.
function Audio.SetVolume(volume: number)
	group.Volume = math.clamp(volume, 0, 1)
end

return Audio
