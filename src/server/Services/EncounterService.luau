--!strict
-- Primeiro encontro: o cliente avisa que vai mostrar a cena de uma espécie; o servidor confere que
-- há um alien dela solto por perto, grava em data.Encounters (uma vez só), replica em
-- Encounter_<Especie> e segura o alien fora por mais um instante.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config.Encounter)
local Species = require(ReplicatedStorage.Shared.Config.Species)
local Types = require(ReplicatedStorage.Shared.Types)
local NetServer = require(script.Parent.Parent.Net.NetServer)
local DataService = require(script.Parent.DataService)
local HuntService = require(script.Parent.HuntService)

local EncounterService = {}

local function sync(player: Player, data: Types.PlayerData)
	for speciesId in data.Encounters do
		player:SetAttribute(`Encounter_{speciesId}`, true)
	end
end

local function onSeen(player: Player, ...: any)
	local speciesId = ... :: string
	local data = DataService:GetData(player)
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if not data or not root or not root:IsA("BasePart") or not Species.ById[speciesId] then
		return
	end
	if data.Encounters[speciesId] or data.Catalog[speciesId] then
		return
	end
	for _, spot in HuntService:GetSpots() do
		local alien = spot.Alien
		if
			spot.State ~= "Out"
			or not alien
			or alien:GetAttribute("Species") ~= speciesId
			or spot.ClaimedBy ~= nil
			or not HuntService:CanUse(spot, player)
		then
			continue
		end
		local position = HuntService:GetAlienPosition(spot)
		if position and (position - root.Position).Magnitude <= Config.Distance + Config.ServerMargin then
			data.Encounters[speciesId] = true
			sync(player, data)
			spot.ExpiresAt += Config.ExtraSeconds
			return
		end
	end
end

function EncounterService:Init()
	DataService.ProfileLoaded:Connect(sync)
end

function EncounterService:Start()
	NetServer.On("EncounterSeen", onSeen)
end

return EncounterService
