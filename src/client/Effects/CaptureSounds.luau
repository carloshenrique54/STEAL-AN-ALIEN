--!strict
-- Os sons do fim do puxão: fanfarra e escadinha de bipes subindo na captura; trombone triste e
-- bipes descendo na fuga. Os bipes são do próprio Roblox e soam mesmo se o outro som não carregar.

local SoundService = game:GetService("SoundService")

local Audio = require(script.Parent.Parent.State.Audio)

-- "Let's Go Home (sting)" (APM Music, 9038314491) e "Sad-Trombone" (190705984).
local WIN_STING = "rbxassetid://9038314491"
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
		Audio.Add(sound)
		sound.Parent = SoundService
		sound:Play()
		task.delay(KEEP_SECONDS, function()
			sound:Destroy()
		end)
	end)
end

function CaptureSounds.Play(captured: boolean, perfect: boolean)
	local notes: { number } = if not captured
		then { 0.8, 0.62, 0.48 }
		elseif perfect then { 1, 1.26, 1.5, 2, 2.52 }
		else { 1, 1.26, 1.5, 2 }
	for index, pitch in notes do
		play(PING, 0.35, pitch, (index - 1) * STEP_SECONDS)
	end
	play(if captured then WIN_STING else LOSE_STING, 0.7, 1, 0)
end

return CaptureSounds
