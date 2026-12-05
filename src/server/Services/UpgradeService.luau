--!strict
-- Melhorias do equipamento de caça. O cliente só pede "melhorar X"; o servidor confere o
-- nível, cobra a Gosma e aplica. Níveis replicados nos atributos Upgrade_<Id> do Player.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local BaseLevels = require(ReplicatedStorage.Shared.Config.BaseLevels)
local Upgrades = require(ReplicatedStorage.Shared.Config.Upgrades)
local BaseProgress = require(ReplicatedStorage.Shared.Logic.BaseProgress)
local UpgradeLogic = require(ReplicatedStorage.Shared.Logic.Upgrades)
local Types = require(ReplicatedStorage.Shared.Types)
local AlienService = require(script.Parent.AlienService)
local BaseService = require(script.Parent.BaseService)
local CurrencyService = require(script.Parent.CurrencyService)
local DataService = require(script.Parent.DataService)
local DetectorService = require(script.Parent.DetectorService)
local LabService = require(script.Parent.LabService)
local NetServer = require(script.Parent.Parent.Net.NetServer)

local UpgradeService = {}

local function syncLevels(player: Player, data: Types.PlayerData)
	player:SetAttribute("BaseLevel", data.BaseLevel)
	for _, kind in Upgrades.List do
		player:SetAttribute(`Upgrade_{kind.Id}`, (data.Upgrades :: any)[kind.Id])
	end
end

local function onBuy(player: Player, ...: any)
	local kind = Upgrades.ById[(...) :: string]
	local data = DataService:GetData(player)
	if not kind or not data or not LabService:Require(player) then
		return
	end
	local levels = data.Upgrades :: any
	local level = levels[kind.Id]
	local cost = UpgradeLogic.NextCost(kind.Costs, level)
	if not cost then
		NetServer.Send(player, "Notice", `{kind.DisplayName} já está no nível máximo.`)
		return
	end
	if not CurrencyService:TrySpend(player, cost) then
		NetServer.Send(player, "Notice", `Gosma insuficiente para melhorar {kind.DisplayName}.`)
		return
	end
	levels[kind.Id] = level + 1
	syncLevels(player, data)
	AlienService:SyncBackpack(player)
	DetectorService:Refresh(player)
	NetServer.Send(player, "Notice", `{kind.DisplayName} melhorado para o nível {level + 1}!`)
end

local function onBaseUpgrade(player: Player)
	local data = DataService:GetData(player)
	if not data or not LabService:Require(player) then
		return
	end
	-- Refazer a base leva o dono para casa: não pode servir de atalho a quem foge com um alien.
	if AlienService:IsCarrying(player) then
		NetServer.Send(player, "Notice", "Entregue o alien antes de melhorar a base.")
		return
	end
	local nextLevel = BaseProgress.Next(BaseLevels.List, data.BaseLevel)
	if not nextLevel then
		NetServer.Send(player, "Notice", "Sua base já está no nível máximo disponível.")
		return
	end
	if not CurrencyService:TrySpend(player, nextLevel.Cost) then
		NetServer.Send(player, "Notice", "Gosma insuficiente para melhorar a base.")
		return
	end
	data.BaseLevel = nextLevel.Level
	player:SetAttribute("BaseLevel", data.BaseLevel)
	BaseService:Rebuild(player)
	NetServer.Send(player, "Notice", `Base melhorada: {nextLevel.Name} ({nextLevel.Chambers} câmaras)!`)
end

function UpgradeService:Init()
	DataService.ProfileLoaded:Connect(syncLevels)
end

function UpgradeService:Start()
	NetServer.On("UpgradeBuy", onBuy)
	NetServer.On("BaseUpgrade", onBaseUpgrade)
end

return UpgradeService
