--!strict
-- Credenciais do jogador local, lidas dos atributos Credential_<ZoneId> que o servidor
-- replica. Só serve para o visual (detector, mira, cercas); quem barra é o servidor.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Zones = require(ReplicatedStorage.Shared.Config.Zones)

local Credentials = {}

function Credentials.CanEnter(zoneId: any): boolean
	local zone = if type(zoneId) == "string" then Zones.ById[zoneId] else nil
	if not zone or zone.CredentialCost == nil then
		return true
	end
	return Players.LocalPlayer:GetAttribute(`Credential_{zone.Id}`) == true
end

return Credentials
