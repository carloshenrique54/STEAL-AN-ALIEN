--!strict
-- O "SOM: SIM/NÃO" do menu: todo som criado pelo jogo entra no mesmo SoundGroup. Os sons do
-- próprio Roblox (passos, etc.) seguem o volume das configurações dele. Vale só na sessão.

local SoundService = game:GetService("SoundService")

local group = Instance.new("SoundGroup")
group.Name = "Jogo"
group.Volume = 1
group.Parent = SoundService

local Audio = {}

function Audio.Add(sound: Sound)
	sound.SoundGroup = group
end

function Audio.IsOn(): boolean
	return group.Volume > 0
end

function Audio.SetOn(on: boolean)
	group.Volume = if on then 1 else 0
end

return Audio
