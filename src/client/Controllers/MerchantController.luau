--!strict
-- Janela dos mercadores: o que cada um compra ou vende. As ofertas e os preços vêm do servidor
-- (MerchantOpen), que também confere tudo no negócio.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Baits = require(ReplicatedStorage.Shared.Config.Baits)
local Config = require(ReplicatedStorage.Shared.Config.Merchants)
local Mutations = require(ReplicatedStorage.Shared.Config.Mutations)
local Rarities = require(ReplicatedStorage.Shared.Config.Rarities)
local Species = require(ReplicatedStorage.Shared.Config.Species)
local Format = require(ReplicatedStorage.Shared.Util.Format)
local NetClient = require(script.Parent.Parent.Net.NetClient)
local Theme = require(script.Parent.Parent.UI.Theme)
local Window = require(script.Parent.Parent.UI.Window)

local Colors = Theme.Colors
local SELL_WIDTH = 120
local BUY_WIDTH = 96
local GAP = 8

local MerchantController = {}

local function message(rows: ScrollingFrame, title: string, detail: string, color: Color3)
	local card = Window.Card(rows, "Empty", 0, Window.TallRowHeight, color)
	Window.Lines(card, title, detail, 0)
end

local function alienRow(rows: ScrollingFrame, order: number, merchantId: string, alien: any)
	local species = Species.ById[alien.Species]
	local rarity = Rarities.ById[species.Rarity]
	local mutation = if alien.Mutation then Mutations.ById[alien.Mutation] else nil
	local card =
		Window.Card(rows, `Alien{alien.Id}`, order, Window.TallRowHeight, Color3.fromHex(rarity.Color))
	Window.Lines(
		card,
		species.DisplayName,
		if mutation then `{rarity.DisplayName}\n{mutation.DisplayName}` else rarity.DisplayName,
		SELL_WIDTH + 16
	)
	local sell = Window.Action(card, "Sell", `VENDER\n+{Format.Number(alien.Value)}`, Colors.Positive)
	Window.AtRight(sell, GAP, SELL_WIDTH)
	Window.Confirmed(sell, function()
		NetClient.Send("MerchantSell", merchantId, alien.Id)
	end)
end

local function baitRow(rows: ScrollingFrame, order: number, merchantId: string, item: any)
	local bait = Baits.ById[item.Id]
	local card = Window.Card(rows, `Bait{item.Id}`, order, Window.TallRowHeight, Color3.fromHex(bait.Color))
	local left = if item.Left then ` · restam {item.Left}` else ""
	Window.Lines(
		card,
		`Isca {bait.DisplayName}`,
		`Na loja: {Format.Number(item.Full)}\nVocê tem {item.Stock}{left}`,
		BUY_WIDTH * 2 + GAP * 2 + 8
	)
	for index, quantity in Baits.BuyQuantities do
		local buy = Window.Action(
			card,
			`Buy{quantity}`,
			`COMPRAR {quantity}\n{Format.Number(item.Price * quantity)}`,
			Colors.Warning
		)
		Window.AtRight(buy, GAP + (#Baits.BuyQuantities - index) * (BUY_WIDTH + GAP), BUY_WIDTH)
		if item.Left == 0 then
			buy.Paint("ESGOTADA", Colors.SurfaceRaised, false)
		end
		buy.Root.Activated:Connect(function()
			NetClient.Send("MerchantBuy", merchantId, item.Id, quantity)
		end)
	end
end

function MerchantController:Start()
	local panels: { [string]: Window.ListPanel } = {}

	local function panelFor(merchant: Config.Merchant): Window.ListPanel
		local panel = panels[merchant.Id]
		if not panel then
			panel = Window.ListPanel({
				Name = `Merchant{merchant.Id}Hud`,
				Title = merchant.DisplayName,
				Subtitle = merchant.Pitch,
				Footer = if merchant.Kind == "Baits"
					then "Pagamento só em Gosma."
					else "Vende o que está na mochila.",
				CloseDistance = Config.Reach,
			})
			panels[merchant.Id] = panel
		end
		return panel
	end

	NetClient.On("MerchantOpen", function(merchantId: any, offers: any)
		local merchant = if type(merchantId) == "string" then Config.ById[merchantId] else nil
		if not merchant or type(offers) ~= "table" then
			return
		end
		local rows = panelFor(merchant).Open()
		local color = Color3.fromHex(merchant.Color)
		if offers.Items then
			for index, item in offers.Items do
				baitRow(rows, index, merchant.Id, item)
			end
			return
		end
		if offers.Wanted then
			local names = {}
			for _, id in offers.Wanted do
				table.insert(names, Species.ById[id].DisplayName)
			end
			message(rows, "Procurados hoje", table.concat(names, ", "), color)
		end
		local aliens = offers.Aliens or {}
		for index, alien in aliens do
			alienRow(rows, index, merchant.Id, alien)
		end
		if #aliens == 0 then
			message(
				rows,
				if offers.Wanted then "Nada que eu procure" else "Mochila vazia",
				"Cace um alien e volte aqui com ele na mochila.",
				color
			)
		end
	end)
end

return MerchantController
