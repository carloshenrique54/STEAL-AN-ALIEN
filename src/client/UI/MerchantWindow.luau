--!strict
-- A janela de um mercador, no desenho da carta: cada alien da mochila ou isca à venda numa linha
-- com a figura 3D. Fecha sozinha quando o jogador se afasta da barraca. Só desenha e pede: as
-- ofertas e os preços vêm do servidor, que também confere o negócio.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Baits = require(ReplicatedStorage.Shared.Config.Baits)
local Config = require(ReplicatedStorage.Shared.Config.Merchants)
local Mutations = require(ReplicatedStorage.Shared.Config.Mutations)
local Rarities = require(ReplicatedStorage.Shared.Config.Rarities)
local Species = require(ReplicatedStorage.Shared.Config.Species)
local Format = require(ReplicatedStorage.Shared.Util.Format)
local Gear = require(ReplicatedStorage.Shared.Visual.Gear)
local NetClient = require(script.Parent.Parent.Net.NetClient)
local Modal = require(script.Parent.Modal)
local Plate = require(script.Parent.Plate)
local Portrait = require(script.Parent.Portrait)
local Theme = require(script.Parent.Theme)
local Window = require(script.Parent.Window)

local Colors = Theme.Colors

local ROW_HEIGHT = 88
local ART = 72
local TEXT_X = ART + 16
local SELL_WIDTH = 112
local BUY_WIDTH = 88
local GAP = 8

local MerchantWindow = {}

export type MerchantWindow = {
	-- Abre (ou reaproveita) a janela e mostra as ofertas que o servidor mandou.
	Show: (offers: any) -> (),
}

local function rootPosition(): Vector3?
	local character = Players.LocalPlayer.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	return if root and root:IsA("BasePart") then root.Position else nil
end

local function card(list: Instance, name: string, order: number): Frame
	local row = Instance.new("Frame")
	row.Name = name
	row.LayoutOrder = order
	row.Size = UDim2.new(1, 0, 0, ROW_HEIGHT)
	Plate.Paint(row, Plate.Sheet, 12, nil, Theme.Stroke.Thin)
	row.Parent = list
	return row
end

local function picture(row: Frame, color: Color3): Frame
	local art = Plate.Art(row, "Art", color:Lerp(Plate.Background, 0.5), 10)
	art.Position = UDim2.fromOffset(8, (ROW_HEIGHT - ART) / 2)
	art.Size = UDim2.fromOffset(ART, ART)
	return art
end

-- Uma linha de texto à direita da figura; `reserved` é a largura dos botões.
local function words(
	row: Frame,
	name: string,
	content: string,
	y: number,
	size: number,
	tint: Color3,
	reserved: number
)
	local label = Plate.Words(row, name, content, size, tint)
	label.Position = UDim2.fromOffset(TEXT_X, y)
	label.Size = UDim2.new(1, -(TEXT_X + reserved), 0, size + 4)
	label.TextXAlignment = Enum.TextXAlignment.Left
end

local function alienRow(list: Instance, order: number, merchantId: string, alien: any)
	local species = Species.ById[alien.Species]
	local rarity = Rarities.ById[species.Rarity]
	local color = Color3.fromHex(rarity.Color)
	local mutation = if alien.Mutation then Mutations.ById[alien.Mutation] else nil

	local row = card(list, `Alien{alien.Id}`, order)
	Portrait.new(picture(row, color), species.Id, false)
	local reserved = SELL_WIDTH + GAP * 2
	words(row, "Title", species.DisplayName, 14, Theme.TextSize.Body, Colors.Light, reserved)
	words(
		row,
		"Rarity",
		rarity.DisplayName,
		36,
		Theme.TextSize.Small,
		color:Lerp(Colors.Light, 0.4),
		reserved
	)
	if mutation then
		words(row, "Mutation", mutation.DisplayName, 56, Theme.TextSize.Small, Plate.Soft, reserved)
	end

	local sell = Window.Action(row, "Sell", `VENDER\n+{Format.Number(alien.Value)}`, Colors.Positive)
	Window.AtRight(sell, GAP, SELL_WIDTH)
	Window.Confirmed(sell, function()
		NetClient.Send("MerchantSell", merchantId, alien.Id)
	end)
end

local function baitRow(list: Instance, order: number, merchantId: string, item: any)
	local bait = Baits.ById[item.Id]
	local color = Color3.fromHex(bait.Color)
	local count = #Baits.BuyQuantities

	local row = card(list, `Bait{item.Id}`, order)
	Portrait.model(picture(row, color), Gear.Figure("Bait", CFrame.identity, color))
	local reserved = count * (BUY_WIDTH + GAP) + GAP
	local left = if item.Left then ` · restam {item.Left}` else ""
	words(row, "Title", bait.DisplayName, 14, Theme.TextSize.Body, Colors.Light, reserved)
	words(row, "Full", `Na loja: {Format.Number(item.Full)}`, 36, Theme.TextSize.Small, Plate.Soft, reserved)
	words(row, "Stock", `Tem {item.Stock}{left}`, 56, Theme.TextSize.Small, Plate.Soft, reserved)

	for index, quantity in Baits.BuyQuantities do
		local buy = Window.Action(
			row,
			`Buy{quantity}`,
			`+{quantity}\n{Format.Number(item.Price * quantity)}`,
			Colors.Warning
		)
		Window.AtRight(buy, GAP + (count - index) * (BUY_WIDTH + GAP), BUY_WIDTH)
		if item.Left == 0 then
			buy.Paint("ESGOTADA", Colors.Warning, false)
		end
		buy.Root.Activated:Connect(function()
			NetClient.Send("MerchantBuy", merchantId, item.Id, quantity)
		end)
	end
end

function MerchantWindow.new(playerGui: Instance, merchant: Config.Merchant): MerchantWindow
	local modal = Modal.new(`Merchant{merchant.Id}Hud`, playerGui)
	local panel = Plate.Window(modal.Gui, {
		Name = "MerchantPanel",
		Title = merchant.DisplayName,
		Icon = "Bag",
		Size = UDim2.new(1, -16, 1, -8),
		MaxSize = Vector2.new(520, 420),
		Accent = Color3.fromHex(merchant.Color),
		Tip = true,
	})
	panel.Close.Activated:Connect(modal.Close)

	local list = Window.List(panel.Body, 0, 0)
	list.Position = UDim2.fromOffset(0, 0)
	list.Size = UDim2.fromScale(1, 1)
	list.ScrollBarImageColor3 = Plate.Soft

	local function message(title: string, detail: string)
		local row = card(list, "Empty", 0)
		local head = Plate.Words(row, "Title", title, Theme.TextSize.Body, Colors.Light)
		head.Position = UDim2.fromOffset(12, 14)
		head.Size = UDim2.new(1, -24, 0, 22)
		local note = Plate.Words(row, "Detail", detail, Theme.TextSize.Small, Plate.Soft)
		note.Position = UDim2.fromOffset(12, 40)
		note.Size = UDim2.new(1, -24, 0, 36)
	end

	local openedAt: Vector3? = nil
	-- os.clock() em que o estoque volta (só para quem tem ciclo).
	local restockAt: number? = nil
	local function tell()
		local left = restockAt and math.ceil(restockAt - os.clock())
		if not left then
			panel.Say(merchant.Pitch)
		elseif left > 0 then
			panel.Say(`Estoque novo em {string.format("%d:%02d", left // 60, left % 60)}.`)
		else
			panel.Say("Chegou estoque novo! Feche e fale comigo de novo.")
		end
	end
	-- Saiu de perto de onde abriu: a janela some.
	RunService.Heartbeat:Connect(function()
		local from, now = openedAt, rootPosition()
		if modal.Gui.Enabled and from and now and (now - from).Magnitude > Config.Reach then
			modal.Close()
		end
		if modal.Gui.Enabled and restockAt then
			tell()
		end
	end)

	return {
		Show = function(offers: any)
			restockAt = if type(offers.RestockIn) == "number" then os.clock() + offers.RestockIn else nil
			tell()
			for _, child in list:GetChildren() do
				if child:IsA("GuiObject") then
					child:Destroy()
				end
			end
			if offers.Items then
				for index, item in offers.Items do
					baitRow(list, index, merchant.Id, item)
				end
			else
				if offers.Wanted then
					local names = {}
					for _, id in offers.Wanted do
						table.insert(names, Species.ById[id].DisplayName)
					end
					message("Procurados hoje", table.concat(names, ", "))
				end
				local aliens = offers.Aliens or {}
				for index, alien in aliens do
					alienRow(list, index, merchant.Id, alien)
				end
				if #aliens == 0 then
					message(
						if offers.Wanted then "Nada que eu procure" else "Mochila vazia",
						"Cace um alien e volte aqui com ele na mochila."
					)
				end
			end
			if not modal.Gui.Enabled then
				openedAt = rootPosition()
				modal.Open()
			end
		end,
	}
end

return MerchantWindow
