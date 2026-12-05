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
local Theme = require(script.Parent.Parent.UI.Theme)
local Window = require(script.Parent.Parent.UI.Window)

local Colors = Theme.Colors
local ACTION_WIDTH = 100
local GAP = 8
local RESERVED = ACTION_WIDTH * 2 + GAP + 16

local BackpackFullController = {}

local function row(parent: Instance, order: number, alien: any, weakest: any)
	local species = Species.ById[alien.Species]
	local rarity = Rarities.ById[species.Rarity]
	local card =
		Window.Card(parent, `Alien{alien.Id}`, order, Window.TallRowHeight, Color3.fromHex(rarity.Color))
	Window.Lines(
		card,
		species.DisplayName,
		`{rarity.DisplayName}\n{Format.Number(alien.GosmaPerSecond)} Gosma/s`,
		RESERVED
	)

	local sell = Window.Action(card, "Sell", `VENDER\n+{Format.Number(alien.Value)}`, Colors.Positive)
	Window.AtTopRight(sell, GAP + ACTION_WIDTH + GAP, ACTION_WIDTH)
	Window.Confirmed(sell, function()
		NetClient.Send("BackpackSell", alien.Id)
	end)

	if not weakest then
		return
	end
	local swap = Window.Action(card, "Swap", "TROCAR", Colors.Accent)
	Window.AtTopRight(swap, GAP, ACTION_WIDTH)
	Window.Confirmed(swap, function()
		NetClient.Send("BackpackSwap", alien.Id, weakest.Id)
	end)

	local worse = weakest.GosmaPerSecond >= alien.GosmaPerSecond
	local leaving = `sai {Species.ById[weakest.Species].DisplayName}`
		.. ` ({Format.Number(weakest.GosmaPerSecond)}/s, +{Format.Number(weakest.Value)})`
	Window.Note(card, if worse then `Cuidado: {leaving} rende igual ou mais` else `Trocar: {leaving}`, worse)
end

function BackpackFullController:Start()
	local panel = Window.ListPanel({
		Name = "BackpackFullHud",
		Title = "Base cheia!",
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
