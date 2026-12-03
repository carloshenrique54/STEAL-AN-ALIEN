--!strict
-- Aparelhos da LOJA (Config/Gadgets). O cliente só pede "comprar X"; o servidor confere se já
-- tem, cobra a Gosma e grava em data.Gadgets. Posse replicada nos atributos Gadget_<Id>.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Gadgets = require(ReplicatedStorage.Shared.Config.Gadgets)
local Types = require(ReplicatedStorage.Shared.Types)
local CurrencyService = require(script.Parent.CurrencyService)
local DataService = require(script.Parent.DataService)
local NetServer = require(script.Parent.Parent.Net.NetServer)

local GadgetService = {}

local function sync(player: Player, data: Types.PlayerData)
	for _, gadget in Gadgets.List do
		player:SetAttribute(`Gadget_{gadget.Id}`, data.Gadgets[gadget.Id] == true)
	end
end

local function onBuy(player: Player, ...: any)
	local gadget = Gadgets.ById[(...) :: string]
	local data = DataService:GetData(player)
	if not gadget or not data then
		return
	end
	if data.Gadgets[gadget.Id] then
		NetServer.Send(player, "Notice", `Você já tem o {gadget.DisplayName}.`)
		return
	end
	if not CurrencyService:TrySpend(player, gadget.Price) then
		NetServer.Send(player, "Notice", `Gosma insuficiente para comprar o {gadget.DisplayName}.`)
		return
	end
	data.Gadgets[gadget.Id] = true
	sync(player, data)
	NetServer.Send(player, "Notice", `{gadget.DisplayName} comprado!`)
end

function GadgetService:Init()
	DataService.ProfileLoaded:Connect(sync)
end

function GadgetService:Start()
	NetServer.On("GadgetBuy", onBuy)
end

return GadgetService
