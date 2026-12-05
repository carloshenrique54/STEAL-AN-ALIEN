--!strict
-- A janela da LOJA: iscas (comprando 1 ou 5) e aparelhos de compra única. O cliente só pede; quem
-- cobra e guarda é o servidor.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Baits = require(ReplicatedStorage.Shared.Config.Baits)
local Gadgets = require(ReplicatedStorage.Shared.Config.Gadgets)
local BaitShop = require(ReplicatedStorage.Shared.Logic.BaitShop)
local Format = require(ReplicatedStorage.Shared.Util.Format)
local NetClient = require(script.Parent.Parent.Net.NetClient)
local Modal = require(script.Parent.Modal)
local Theme = require(script.Parent.Theme)
local Window = require(script.Parent.Window)

local Colors = Theme.Colors

local QUANTITY_WIDTH = 116
local GADGET_WIDTH = 132
local GAP = 8

local ShopWindow = {}

local function baitRow(list: Instance, bait: Baits.Bait)
	local player = Players.LocalPlayer
	local card = Window.Card(list, bait.Id, bait.Order, Window.RowHeight, Color3.fromHex(bait.Color))
	local reserved = #Baits.BuyQuantities * (QUANTITY_WIDTH + GAP) + 16
	local _, detail = Window.Lines(card, `Isca {bait.DisplayName}`, "", reserved)
	local stock = `BaitStock_{bait.Id}`

	for index, quantity in Baits.BuyQuantities do
		local buy = Window.Action(card, `Buy{quantity}`, "", Colors.Warning)
		local fromRight = #Baits.BuyQuantities - index
		Window.AtRight(buy, GAP + fromRight * (QUANTITY_WIDTH + GAP), QUANTITY_WIDTH)
		Window.Watch(player, { stock, "Gosma" }, function()
			local gosma = Window.Number(player, "Gosma", 0)
			local owned = Window.Number(player, stock, 0)
			-- Perto do limite ou com pouca Gosma o servidor compra menos: o botão já diz quanto.
			local plan = BaitShop.Plan(gosma, owned, bait.Price, quantity, Baits.MaxStock)
			if plan.Count > 0 then
				buy.Paint(`+{plan.Count}\n{Format.Number(plan.Cost)}`, Colors.Warning, true)
			elseif plan.Limit == "Full" then
				buy.Paint("CHEIO", Colors.Warning, false)
			else
				local missing = math.ceil(bait.Price * quantity - gosma)
				buy.Paint(`+{quantity}\nFALTAM {Format.Number(missing)}`, Colors.Warning, false)
			end
		end)
		buy.Root.Activated:Connect(function()
			NetClient.Send("BaitBuy", bait.Id, quantity)
		end)
	end

	Window.Watch(player, { stock }, function()
		detail.Text = `Cada: {Format.Number(bait.Price)}\nTem: {Window.Number(player, stock, 0)}`
	end)
end

local function gadgetRow(list: Instance, gadget: Gadgets.Gadget, order: number)
	local player = Players.LocalPlayer
	local card = Window.Card(list, gadget.Id, order, Window.RowHeight, Colors.Accent)
	Window.Lines(card, gadget.DisplayName, gadget.Description, GADGET_WIDTH + 24)
	local buy = Window.Action(card, "Buy", "", Colors.Warning)
	Window.AtRight(buy, GAP, GADGET_WIDTH)

	local owned = `Gadget_{gadget.Id}`
	Window.Watch(player, { owned, "Gosma" }, function()
		if player:GetAttribute(owned) == true then
			buy.Paint("COMPRADO", Colors.Positive, true)
		else
			local enabled, text = Window.Price("COMPRAR", gadget.Price, Window.Number(player, "Gosma", 0))
			buy.Paint(text, Colors.Warning, enabled)
		end
	end)
	buy.Root.Activated:Connect(function()
		if player:GetAttribute(owned) ~= true then
			NetClient.Send("GadgetBuy", gadget.Id)
		end
	end)
end

function ShopWindow.new(playerGui: Instance): Modal.Modal
	local modal = Modal.new("ShopHud", playerGui)
	local rows = #Baits.List + #Gadgets.List
	local height = Window.ContentTop + rows * (Window.RowHeight + 8) + 14
	local panel =
		Window.new(modal.Gui, "ShopPanel", "Loja", UDim2.new(0, 460, 1, -8), Vector2.new(460, height))
	panel.Close.Activated:Connect(modal.Close)

	local list = Window.List(panel.Root, Window.ContentTop, 6)
	for _, bait in Baits.List do
		baitRow(list, bait)
	end
	for index, gadget in Gadgets.List do
		gadgetRow(list, gadget, #Baits.List + index)
	end
	return modal
end

return ShopWindow
