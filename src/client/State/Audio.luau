--!strict
-- Volume do jogo: todo som criado pelo jogo entra no mesmo SoundGroup. Os sons do próprio
-- Roblox (passos, etc.) seguem o volume das configurações dele.

local SoundService = game:GetService("SoundService")

local group = Instance.new("SoundGroup")
group.Name = "Jogo"
group.Volume = 1
group.Parent = SoundService

local Audio = {}

function Audio.Add(sound: Sound)
	sound.SoundGroup = group
end

-- De 0 (mudo) a 1.
function Audio.SetVolume(volume: number)
	group.Volume = math.clamp(volume, 0, 1)
end

return Audio
