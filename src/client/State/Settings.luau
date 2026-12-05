--!strict
-- As configurações em uso no cliente. Valem na hora; o servidor grava no perfil, e o que veio
-- de lá (atributos Setting_<Nome>) só é aplicado enquanto o jogador não mexeu nesta sessão.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config.Settings)
local Settings = require(ReplicatedStorage.Shared.Logic.Settings)
local Signal = require(ReplicatedStorage.Shared.Util.Signal)
local NetClient = require(script.Parent.Parent.Net.NetClient)
local Audio = require(script.Parent.Audio)

local player = Players.LocalPlayer
local changed = Signal.new() :: Signal.Signal<boolean>
local volume: number = Config.Defaults.Volume
local detectorSound: boolean = Config.Defaults.DetectorSound
local animations: boolean = Config.Defaults.Animations
local edited = false
local latest = 0

local SettingsState = {}

local function apply()
	Audio.SetVolume(volume / 100)
	changed:Fire(true)
end

local function load()
	if edited then
		return
	end
	local savedVolume = player:GetAttribute("Setting_Volume")
	local savedDetector = player:GetAttribute("Setting_DetectorSound")
	local savedAnimations = player:GetAttribute("Setting_Animations")
	if type(savedAnimations) == "boolean" then
		animations = savedAnimations
	end
	if type(savedVolume) == "number" then
		volume = savedVolume
	end
	if type(savedDetector) == "boolean" then
		detectorSound = savedDetector
	end
	apply()
end

local function save()
	edited = true
	apply()
	latest += 1
	local mine = latest
	task.delay(Config.SendDelaySeconds, function()
		if mine == latest then
			NetClient.Send("SettingsSet", volume, detectorSound, animations)
		end
	end)
end

function SettingsState.Volume(): number
	return volume
end

function SettingsState.DetectorSound(): boolean
	return detectorSound
end

function SettingsState.Animations(): boolean
	return animations
end

function SettingsState.ToggleAnimations()
	animations = not animations
	save()
end

-- Um passo para mais (1) ou para menos (-1).
function SettingsState.StepVolume(direction: number)
	volume = Settings.Volume(volume + direction * Config.VolumeStep, Config.VolumeStep)
	save()
end

function SettingsState.ToggleDetectorSound()
	detectorSound = not detectorSound
	save()
end

-- Chama agora e a cada mudança.
function SettingsState.Observe(callback: () -> ())
	changed:Connect(callback)
	callback()
end

player:GetAttributeChangedSignal("Setting_Volume"):Connect(load)
player:GetAttributeChangedSignal("Setting_DetectorSound"):Connect(load)
player:GetAttributeChangedSignal("Setting_Animations"):Connect(load)
load()

return SettingsState
