--!strict
-- A janela da LOJA, no desenho da carta: uma prateleira com as iscas (comprando 1 ou 5) e a aba
-- dos aparelhos de compra única, cada coisa com a sua figura 3D. O cliente só pede; quem cobra e
-- guarda é o servidor.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Baits = require(ReplicatedStorage.Shared.Config.Baits)
local Gadgets = require(ReplicatedStorage.Shared.Config.Gadgets)
local BaitShop = require(ReplicatedStorage.Shared.Logic.BaitShop)
local Format = require(ReplicatedStorage.Shared.Util.Format)
local Gear = require(ReplicatedStorage.Shared.Visual.Gear)
local NetClient = require(script.Parent.Parent.Net.NetClient)
local Kit = require(script.Parent.Kit)
local Modal = require(script.Parent.Modal)
local Plate = require(script.Parent.Plate)
local Portrait = require(script.Parent.Portrait)
local Theme = require(script.Parent.Theme)
local Window = require(script.Parent.Window)

local Colors = Theme.Colors

local TITLE_WIDTH = 120
local TAB_WIDTH = 140
local GAP = 8
local PAD = 6
local NAME_HEIGHT = 20
local STOCK_HEIGHT = 16
local BUY_HEIGHT = 44
local GADGET_HEIGHT = 96
local GADGET_ART = 80
local GADGET_ACTION = 124
local GREETING = "Toque numa isca que eu conto o que ela faz, chefe."

local ShopWindow = {}

type Say = (line: string) -> ()

-- Um cartão da prateleira: figura num quadro na cor da isca, nome, estoque e os botões.
local function baitCard(shelf: Instance, index: number, bait: Baits.Bait, say: Say, open: () -> boolean)
	local player = Players.LocalPlayer
	local color = Color3.fromHex(bait.Color)
	local count = #Baits.List

	local card = Instance.new("Frame")
	card.Name = bait.Id
	card.Position = UDim2.new((index - 1) / count, GAP / 2, 0, 0)
	card.Size = UDim2.new(1 / count, -GAP, 1, 0)
	Plate.Paint(card, Plate.Sheet, 12, nil, Theme.Stroke.Thin)
	card.Parent = shelf

	-- O que sobra abaixo da figura: nome, estoque e botões.
	local below = NAME_HEIGHT + STOCK_HEIGHT + BUY_HEIGHT + PAD * 3
	local art = Plate.Art(card, "Art", color:Lerp(Plate.Background, 0.5), 10)
	art.Position = UDim2.fromOffset(PAD, PAD)
	art.Size = UDim2.new(1, -PAD * 2, 1, -(below + PAD))
	Portrait.model(art, Gear.Figure("Bait", CFrame.identity, color))

	local name = Plate.Words(card, "Name", bait.DisplayName, Theme.TextSize.Body, Colors.Light)
	name.Position = UDim2.new(0, PAD, 1, -below + 2)
	name.Size = UDim2.new(1, -PAD * 2, 0, NAME_HEIGHT)
	local stock = Plate.Words(card, "Stock", "", Theme.TextSize.Small, Plate.Soft)
	stock.Position = UDim2.new(0, PAD, 1, -(STOCK_HEIGHT + BUY_HEIGHT + PAD * 2))
	stock.Size = UDim2.new(1, -PAD * 2, 0, STOCK_HEIGHT)

	-- Tocar na figura ou no nome faz o BIP falar da isca.
	local about = Instance.new("TextButton")
	about.Name = "About"
	about.Text = ""
	about.BackgroundTransparency = 1
	about.Size = UDim2.new(1, 0, 1, -(BUY_HEIGHT + PAD * 2))
	about.ZIndex = 3
	about.Parent = card
	about.Activated:Connect(function()
		say(bait.Pitch)
	end)

	local attribute = `BaitStock_{bait.Id}`
	local quantities = #Baits.BuyQuantities
	for position, quantity in Baits.BuyQuantities do
		local buy = Window.Action(card, `Buy{quantity}`, "", Colors.Warning)
		buy.Root.Position = UDim2.new((position - 1) / quantities, PAD / 2, 1, -(BUY_HEIGHT + PAD))
		buy.Root.Size = UDim2.new(1 / quantities, -PAD, 0, BUY_HEIGHT)
		Window.Watch(player, { attribute, "Gosma" }, function()
			local gosma = Window.Number(player, "Gosma", 0)
			local owned = Window.Number(player, attribute, 0)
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

	local shown: number? = nil
	Window.Watch(player, { attribute }, function()
		local owned = Window.Number(player, attribute, 0)
		stock.Text = `Tem {owned} de {Baits.MaxStock}`
		if shown and owned > shown and open() then
			say(`Isca {bait.DisplayName} guardada, chefe! Agora são {owned}.`)
			Plate.Pop(art)
		end
		shown = owned
	end)
end

local function gadgetCard(
	list: Instance,
	gadget: Gadgets.Gadget,
	order: number,
	say: Say,
	open: () -> boolean
)
	local player = Players.LocalPlayer

	local card = Instance.new("Frame")
	card.Name = gadget.Id
	card.LayoutOrder = order
	card.Size = UDim2.new(1, 0, 0, GADGET_HEIGHT)
	Plate.Paint(card, Plate.Sheet, 12, nil, Theme.Stroke.Thin)
	card.Parent = list

	local art = Plate.Art(card, "Art", Colors.Accent:Lerp(Plate.Background, 0.5), 10)
	art.Position = UDim2.fromOffset(8, (GADGET_HEIGHT - GADGET_ART) / 2)
	art.Size = UDim2.fromOffset(GADGET_ART, GADGET_ART)
	Portrait.model(art, Gear.Figure(gadget.Id, CFrame.identity))

	local textX = GADGET_ART + 18
	local function words(id: string, content: string, y: number, height: number, size: number, tint: Color3)
		local label = Plate.Words(card, id, content, size, tint)
		label.Position = UDim2.fromOffset(textX, y)
		label.Size = UDim2.new(1, -(textX + GADGET_ACTION + 16), 0, height)
		label.TextXAlignment = Enum.TextXAlignment.Left
	end
	words("Title", gadget.DisplayName, 18, 22, Theme.TextSize.Body, Colors.Light)
	words("Detail", gadget.Description, 44, 34, Theme.TextSize.Small, Plate.Soft)

	local buy = Window.Action(card, "Buy", "", Colors.Warning)
	Window.AtRight(buy, 8, GADGET_ACTION)

	local attribute = `Gadget_{gadget.Id}`
	local shown: boolean? = nil
	Window.Watch(player, { attribute, "Gosma" }, function()
		local owned = player:GetAttribute(attribute) == true
		if owned then
			buy.Paint("COMPRADO", Colors.Positive, true)
		else
			local enabled, text = Window.Price("COMPRAR", gadget.Price, Window.Number(player, "Gosma", 0))
			buy.Paint(text, Colors.Warning, enabled)
		end
		if shown == false and owned and open() then
			say(`{gadget.DisplayName} é seu, chefe! V tira e guarda.`)
			Plate.Pop(art)
		end
		shown = owned
	end)
	buy.Root.Activated:Connect(function()
		if player:GetAttribute(attribute) ~= true then
			NetClient.Send("GadgetBuy", gadget.Id)
		end
	end)
end

function ShopWindow.new(playerGui: Instance): Modal.Modal
	local modal = Modal.new("ShopHud", playerGui)
	-- Em telas baixas (celular) a janela ocupa a altura toda e as figuras encolhem.
	local panel = Plate.Window(modal.Gui, {
		Name = "ShopPanel",
		Title = "LOJA",
		Icon = "Bag",
		Size = UDim2.new(1, -16, 1, -8),
		MaxSize = Vector2.new(600, 400),
		Accent = Colors.Warning,
		HeaderWidth = TITLE_WIDTH,
		Tip = true,
	})
	panel.Close.Activated:Connect(modal.Close)

	local function open(): boolean
		return modal.Gui.Enabled
	end

	local tabs = Plate.Box(panel.Root, "Tabs", TITLE_WIDTH + 18, 10, 0, Modal.CloseSize)
	tabs.Size = UDim2.new(1, -(TITLE_WIDTH + Modal.CloseSize + 34), 0, Modal.CloseSize)

	local shelf = Plate.Box(panel.Body, "Baits", 0, 0, 0, 0)
	shelf.Size = UDim2.fromScale(1, 1)
	for index, bait in Baits.List do
		baitCard(shelf, index, bait, panel.Say, open)
	end

	local gadgets = Window.List(panel.Body, 0, 0)
	gadgets.Name = "Gadgets"
	gadgets.Position = UDim2.fromOffset(0, 0)
	gadgets.Size = UDim2.fromScale(1, 1)
	gadgets.ScrollBarImageColor3 = Plate.Soft
	for index, gadget in Gadgets.List do
		gadgetCard(gadgets, gadget, index, panel.Say, open)
	end

	local pages = {
		{ Title = "ISCAS", Content = shelf :: GuiObject, Line = GREETING },
		{ Title = "APARELHOS", Content = gadgets :: GuiObject, Line = "Compra única: é seu para sempre." },
	}
	local buttons: { Kit.Button } = {}
	local words: { TextLabel } = {}
	local current = 1

	local function show(index: number)
		current = index
		for other, page in pages do
			local chosen = other == index
			page.Content.Visible = chosen
			buttons[other].Face.BackgroundColor3 = if chosen then Colors.Warning else Plate.Slot
			words[other].TextColor3 = if chosen then Colors.Text else Colors.Light
		end
		panel.Say(pages[index].Line)
	end

	for index, page in pages do
		local button = Kit.Button(tabs, page.Title, Plate.Slot, Theme.Radius.Small)
		button.Root.Position = UDim2.new((index - 1) / #pages, 2, 0, 0)
		button.Root.Size = UDim2.new(1 / #pages, -4, 0, Modal.CloseSize)
		local widest = Instance.new("UISizeConstraint")
		widest.MaxSize = Vector2.new(TAB_WIDTH, Modal.CloseSize)
		widest.Parent = button.Root
		local label = Plate.Words(button.Face, "Label", page.Title, Theme.TextSize.Body, Colors.Light)
		label.Position = UDim2.fromOffset(4, 0)
		label.Size = UDim2.new(1, -8, 1, 0)
		buttons[index], words[index] = button, label
		button.Root.Activated:Connect(function()
			show(index)
		end)
	end

	modal.Gui:GetPropertyChangedSignal("Enabled"):Connect(function()
		if modal.Gui.Enabled then
			show(current)
		end
	end)
	show(current)

	return modal
end

return ShopWindow
