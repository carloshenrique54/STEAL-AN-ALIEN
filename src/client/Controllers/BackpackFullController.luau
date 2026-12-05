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
local PlateList = require(script.Parent.Parent.UI.PlateList)
local Plate = require(script.Parent.Parent.UI.Plate)
local Portrait = require(script.Parent.Parent.UI.Portrait)
local Theme = require(script.Parent.Parent.UI.Theme)
local Window = require(script.Parent.Parent.UI.Window)

local Colors = Theme.Colors
local ACTION_WIDTH = 92
local NOTE_HEIGHT = 28
local GAP = 8
local RESERVED = ACTION_WIDTH * 2 + GAP * 3

local BackpackFullController = {}

local function row(list: Instance, order: number, alien: any, weakest: any)
	local species = Species.ById[alien.Species]
	local rarity = Rarities.ById[species.Rarity]
	local color = Color3.fromHex(rarity.Color)

	local height = PlateList.RowHeight + if weakest then NOTE_HEIGHT else 0
	local card = PlateList.Card(list, `Alien{alien.Id}`, order, height)
	Portrait.new(PlateList.Picture(card, color), species.Id, false)
	local function line(name: string, content: string, y: number, size: number, tint: Color3)
		PlateList.Words(card, name, content, y, size, tint, RESERVED)
	end
	line("Title", species.DisplayName, 14, Theme.TextSize.Body, Colors.Light)
	line("Rarity", rarity.DisplayName, 36, Theme.TextSize.Small, color:Lerp(Colors.Light, 0.4))
	line("Rate", `{Format.Number(alien.GosmaPerSecond)} Gosma/s`, 56, Theme.TextSize.Small, Plate.Soft)

	local sell = Window.Action(card, "Sell", `VENDER\n+{Format.Number(alien.Value)}`, Colors.Positive)
	Window.AtTopRight(sell, GAP + ACTION_WIDTH + GAP, ACTION_WIDTH)
	sell.Root.Position = UDim2.new(1, -(GAP + ACTION_WIDTH + GAP), 0, 22)
	Window.Confirmed(sell, function()
		NetClient.Send("BackpackSell", alien.Id)
	end)

	if not weakest then
		return
	end
	local swap = Window.Action(card, "Swap", "TROCAR", Colors.Accent)
	Window.AtTopRight(swap, GAP, ACTION_WIDTH)
	swap.Root.Position = UDim2.new(1, -GAP, 0, 22)
	Window.Confirmed(swap, function()
		NetClient.Send("BackpackSwap", alien.Id, weakest.Id)
	end)

	local worse = weakest.GosmaPerSecond >= alien.GosmaPerSecond
	local leaving = `sai {Species.ById[weakest.Species].DisplayName}`
		.. ` ({Format.Number(weakest.GosmaPerSecond)}/s, +{Format.Number(weakest.Value)})`
	PlateList.Note(
		card,
		if worse then `Cuidado: {leaving} rende igual ou mais` else `Trocar: {leaving}`,
		worse
	)
end

function BackpackFullController:Start()
	local panel = PlateList.new({
		Name = "BackpackFullHud",
		Title = "BASE CHEIA!",
		Icon = "Backpack",
		Accent = Colors.Danger,
		Tip = "Sem câmara livre: venda ou troque, chefe. Ou melhore a base no computador.",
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
