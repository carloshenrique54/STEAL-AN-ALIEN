--!strict
-- Configurações salvas no perfil, replicadas nos atributos Setting_<Nome> do Player.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config.Settings)
local Settings = require(ReplicatedStorage.Shared.Logic.Settings)
local Types = require(ReplicatedStorage.Shared.Types)
local NetServer = require(script.Parent.Parent.Net.NetServer)
local DataService = require(script.Parent.DataService)

local SettingsService = {}

local function sync(player: Player, data: Types.PlayerData)
	player:SetAttribute("Setting_Volume", data.Settings.Volume)
	player:SetAttribute("Setting_DetectorSound", data.Settings.DetectorSound)
	player:SetAttribute("Setting_Animations", data.Settings.Animations)
end

local function onSet(player: Player, ...: any)
	local volume, detectorSound, animations = ...
	local data = DataService:GetData(player)
	if not data then
		return
	end
	data.Settings.Volume = Settings.Volume(volume :: number, Config.VolumeStep)
	data.Settings.DetectorSound = detectorSound :: boolean
	data.Settings.Animations = animations :: boolean
	sync(player, data)
end

function SettingsService:Init()
	DataService.ProfileLoaded:Connect(sync)
end

function SettingsService:Start()
	NetServer.On("SettingsSet", onSet)
end

return SettingsService
