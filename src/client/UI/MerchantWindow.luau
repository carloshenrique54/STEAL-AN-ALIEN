--!strict
-- A janela de um mercador (UI/PlateList): cada alien da mochila ou isca à venda numa linha com a
-- figura 3D. Só desenha e pede: as ofertas e os preços vêm do servidor, que também confere o
-- negócio.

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
local PlateList = require(script.Parent.PlateList)
local Plate = require(script.Parent.Plate)
local Portrait = require(script.Parent.Portrait)
local Theme = require(script.Parent.Theme)
local WantedPoster = require(script.Parent.WantedPoster)
local Window = require(script.Parent.Window)

local Colors = Theme.Colors

local SELL_WIDTH = 112
local BUY_WIDTH = 88
local GAP = 8

local MerchantWindow = {}

export type MerchantWindow = {
	-- Abre (ou reaproveita) a janela e mostra as ofertas que o servidor mandou.
	Show: (offers: any) -> (),
}

local function alienRow(list: Instance, order: number, merchantId: string, alien: any)
	local species = Species.ById[alien.Species]
	local rarity = Rarities.ById[species.Rarity]
	local color = Color3.fromHex(rarity.Color)
	local mutation = if alien.Mutation then Mutations.ById[alien.Mutation] else nil

	local row = PlateList.Card(list, `Alien{alien.Id}`, order)
	Portrait.new(PlateList.Picture(row, color), species.Id, false)
	local reserved = SELL_WIDTH + GAP * 2
	local function line(name: string, content: string, y: number, size: number, tint: Color3)
		PlateList.Words(row, name, content, y, size, tint, reserved)
	end
	line("Title", species.DisplayName, 14, Theme.TextSize.Body, Colors.Light)
	line("Rarity", rarity.DisplayName, 36, Theme.TextSize.Small, color:Lerp(Colors.Light, 0.4))
	if mutation then
		line("Mutation", mutation.DisplayName, 56, Theme.TextSize.Small, Plate.Soft)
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

	local row = PlateList.Card(list, `Bait{item.Id}`, order)
	Portrait.model(PlateList.Picture(row, color), Gear.Figure("Bait", CFrame.identity, color))
	local reserved = count * (BUY_WIDTH + GAP) + GAP
	local function line(name: string, content: string, y: number, size: number, tint: Color3)
		PlateList.Words(row, name, content, y, size, tint, reserved)
	end
	local left = if item.Left then ` · restam {item.Left}` else ""
	line("Title", bait.DisplayName, 14, Theme.TextSize.Body, Colors.Light)
	line("Full", `Na loja: {Format.Number(item.Full)}`, 36, Theme.TextSize.Small, Plate.Soft)
	line("Stock", `Tem {item.Stock}{left}`, 56, Theme.TextSize.Small, Plate.Soft)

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

function MerchantWindow.new(merchant: Config.Merchant): MerchantWindow
	local window = PlateList.new({
		Name = `Merchant{merchant.Id}Hud`,
		Title = merchant.DisplayName,
		Icon = "Bag",
		Accent = Color3.fromHex(merchant.Color),
		Tip = merchant.Pitch,
		CloseDistance = Config.Reach,
	})

	-- os.clock() em que o estoque volta (só para quem tem ciclo).
	local restockAt: number? = nil
	local function tell()
		local left = restockAt and math.ceil(restockAt - os.clock())
		if not left then
			window.Say(merchant.Pitch)
		elseif left > 0 then
			window.Say(`Estoque novo em {string.format("%d:%02d", left // 60, left % 60)}.`)
		else
			window.Say("Chegou estoque novo! Feche e fale comigo de novo.")
		end
	end
	RunService.Heartbeat:Connect(function()
		if restockAt and window.IsOpen() then
			tell()
		end
	end)

	return {
		Show = function(offers: any)
			restockAt = if type(offers.RestockIn) == "number" then os.clock() + offers.RestockIn else nil
			tell()
			local list = window.Open()
			if offers.Items then
				for index, item in offers.Items do
					baitRow(list, index, merchant.Id, item)
				end
				return
			end
			if offers.Wanted then
				WantedPoster.Row(list, 0, offers.Wanted)
			end
			local aliens = offers.Aliens or {}
			for index, alien in aliens do
				alienRow(list, index, merchant.Id, alien)
			end
			if #aliens == 0 then
				PlateList.Message(
					list,
					if offers.Wanted then "Nenhum procurado com você" else "Mochila vazia",
					if offers.Wanted
						then "Traga um deles na mochila para receber a recompensa."
						else "Cace um alien e volte aqui com ele na mochila.",
					1
				)
			end
		end,
	}
end

return MerchantWindow
