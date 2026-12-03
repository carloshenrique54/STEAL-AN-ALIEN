--!strict
-- Janela de base cheia: os aliens que não couberam nas câmaras, com "Vender" e "Trocar" (entra
-- no lugar do que menos produz, que é vendido). Cada botão pede um segundo toque. A lista e os
-- valores vêm do servidor, que também confere se o jogador está junto ao Painel de Descarga.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local BackpackConfig = require(ReplicatedStorage.Shared.Config.Backpack)
local Rarities = require(ReplicatedStorage.Shared.Config.Rarities)
local Species = require(ReplicatedStorage.Shared.Config.Species)
local Format = require(ReplicatedStorage.Shared.Util.Format)
local NetClient = require(script.Parent.Parent.Net.NetClient)
local Widgets = require(script.Parent.Parent.UI.Widgets)

local Colors = Widgets.Colors
local ROW_HEIGHT = 86

local BackpackFullController = {}

local function row(parent: Instance, order: number, alien: any, weakest: any)
	local species = Species.ById[alien.Species]
	local rarity = Rarities.ById[species.Rarity]
	local rarityColor = Color3.fromHex(rarity.Color)
	local card = Widgets.Card(parent, `Alien{alien.Id}`, order, ROW_HEIGHT, rarityColor)

	local title = Widgets.Label(card, `{species.DisplayName} · {rarity.DisplayName}`, 15, rarityColor)
	title.Position = UDim2.fromOffset(22, 8)
	title.Size = UDim2.new(1, -222, 0, 20)
	local rate = Widgets.Label(card, `{Format.Number(alien.GosmaPerSecond)} Gosma/s`, 13, Color3.new(1, 1, 1))
	rate.Position = UDim2.fromOffset(22, 30)
	rate.Size = UDim2.new(1, -222, 0, 18)

	local sell = Widgets.Button(card, "Sell", `VENDER\n+{Format.Number(alien.Value)}`, Colors.Yellow)
	sell.AnchorPoint = Vector2.new(1, 0)
	sell.Position = UDim2.new(1, -104, 0, 8)
	sell.Size = UDim2.fromOffset(90, 46)
	Widgets.Confirmed(sell, function()
		NetClient.Send("BackpackSell", alien.Id)
	end)

	if not weakest then
		return
	end
	local swap = Widgets.Button(card, "Swap", "TROCAR", Colors.Cyan)
	swap.AnchorPoint = Vector2.new(1, 0)
	swap.Position = UDim2.new(1, -8, 0, 8)
	swap.Size = UDim2.fromOffset(90, 46)
	Widgets.Confirmed(swap, function()
		NetClient.Send("BackpackSwap", alien.Id, weakest.Id)
	end)

	local worse = weakest.GosmaPerSecond >= alien.GosmaPerSecond
	local leaving = `sai {Species.ById[weakest.Species].DisplayName}`
		.. ` ({Format.Number(weakest.GosmaPerSecond)}/s), vendido por +{Format.Number(weakest.Value)}`
	local detail = if worse then `Atenção: {leaving}, e rende igual ou mais!` else `Trocar: {leaving}`
	local note = Widgets.FitLabel(card, detail, 12, if worse then Colors.Orange else Colors.Muted)
	note.Position = UDim2.fromOffset(22, 60)
	note.Size = UDim2.new(1, -30, 0, 18)
end

function BackpackFullController:Start()
	local panel = Widgets.ListPanel({
		Name = "BackpackFullHud",
		Title = "Base cheia!",
		TitleColor = Colors.Orange,
		Subtitle = "Sem câmara livre. Venda ou troque:",
		Footer = "Ou melhore a base no Laboratório: mais câmaras.",
		CloseDistance = BackpackConfig.ManageDistance / 2,
	})

	NetClient.On("BackpackLeftovers", function(carried: any, weakest: any)
		if type(carried) ~= "table" or #carried == 0 then
			panel.Close()
			return
		end
		local rows = panel.Open()
		for index, alien in carried do
			row(rows, index, alien, weakest)
		end
	end)
end

return BackpackFullController
