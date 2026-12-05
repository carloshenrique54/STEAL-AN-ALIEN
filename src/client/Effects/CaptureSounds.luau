--!strict
-- Os sons do fim do puxão: música e escadinha de bipes subindo na captura; trombone triste e
-- bipes descendo na fuga. Os bipes são do próprio Roblox e soam mesmo se o outro som não carregar.
-- A música da captura tem opções (Config/CaptureMusic).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local SoundService = game:GetService("SoundService")

local Config = require(ReplicatedStorage.Shared.Config.CaptureMusic)

local Audio = require(script.Parent.Parent.State.Audio)

-- "Sad-Trombone" (190705984).
local LOSE_STING = "rbxassetid://190705984"
local PING = "rbxasset://sounds/electronicpingshort.wav"
local STEP_SECONDS = 0.08
local KEEP_SECONDS = 5

local CaptureSounds = {}

local function play(id: string, volume: number, pitch: number, delay: number)
	task.delay(delay, function()
		local sound = Instance.new("Sound")
		sound.SoundId = id
		sound.Volume = volume
		sound.PlaybackSpeed = pitch
		Audio.Add(sound, "Capture")
		sound.Parent = SoundService
		sound:Play()
		task.delay(KEEP_SECONDS, function()
			sound:Destroy()
		end)
	end)
end

-- A opção em uso; o comando /somcaptura troca na sessão (atributo CaptureMusic).
local function chosen(): Config.Option
	local index = Players.LocalPlayer:GetAttribute("CaptureMusic")
	local option = if type(index) == "number" then Config.Options[index] else nil
	return option or Config.Options[Config.Chosen]
end

function CaptureSounds.Play(captured: boolean, perfect: boolean)
	local notes: { number } = if not captured
		then { 0.8, 0.62, 0.48 }
		elseif perfect then { 1, 1.26, 1.5, 2, 2.52 }
		else { 1, 1.26, 1.5, 2 }
	for index, pitch in notes do
		play(PING, 0.35, pitch, (index - 1) * STEP_SECONDS)
	end
	local music = if captured then chosen().Id else LOSE_STING
	if music then
		play(music, 0.7, 1, 0)
	end
end

-- Toca a captura sempre que o comando de teste escolhe uma opção.
Players.LocalPlayer:GetAttributeChangedSignal("CaptureMusicAt"):Connect(function()
	CaptureSounds.Play(true, false)
end)

return CaptureSounds
