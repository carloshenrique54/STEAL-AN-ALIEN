--!strict
-- Janela de base cheia: os aliens que não couberam nas câmaras, com "Vender" e "Trocar" (entra
-- no lugar do que menos produz, que é vendido). Cada botão pede um segundo toque. A lista e os
-- valores vêm do servidor, que também confere se o jogador está junto ao Painel de Descarga.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local BackpackConfig = require(ReplicatedStorage.Shared.Config.Backpack)
local Rarities = require(ReplicatedStorage.Shared.Config.Rarities)
local Species = require(ReplicatedStorage.Shared.Config.Species)
local Format = require(ReplicatedStorage.Shared.Util.Format)
local NetClient = require(script.Parent.Parent.Net.NetClient)

local CYAN = Color3.fromRGB(0, 229, 255)
local YELLOW = Color3.fromRGB(255, 205, 40)
local ORANGE = Color3.fromRGB(255, 140, 0)
local RED = Color3.fromRGB(255, 90, 90)
local PANEL = Color3.fromRGB(20, 24, 36)
local CARD = Color3.fromRGB(34, 40, 58)
local CONFIRM_SECONDS = 3
local ROW_HEIGHT = 86

local BackpackFullController = {}

local function round(parent: Instance, radius: number)
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, radius)
	corner.Parent = parent
end

local function label(parent: Instance, content: string, size: number, color: Color3): TextLabel
	local new = Instance.new("TextLabel")
	new.BackgroundTransparency = 1
	new.Font = Enum.Font.FredokaOne
	new.TextSize = size
	new.TextColor3 = color
	new.TextXAlignment = Enum.TextXAlignment.Left
	new.TextTruncate = Enum.TextTruncate.AtEnd
	new.Text = content
	new.Parent = parent
	return new
end

local function button(parent: Instance, name: string, content: string, color: Color3): TextButton
	local new = Instance.new("TextButton")
	new.Name = name
	new.BackgroundColor3 = color
	new.Font = Enum.Font.FredokaOne
	new.TextSize = 14
	new.TextColor3 = PANEL
	new.Text = content
	new.Parent = parent
	round(new, 8)
	return new
end

-- Só envia no segundo toque, dado em até CONFIRM_SECONDS.
local function confirmed(control: TextButton, action: () -> ())
	local armed = 0
	local text, color = control.Text, control.BackgroundColor3
	control.Activated:Connect(function()
		if os.clock() < armed then
			armed = 0
			control.Text, control.BackgroundColor3 = text, color
			action()
			return
		end
		local until_ = os.clock() + CONFIRM_SECONDS
		armed = until_
		control.Text, control.BackgroundColor3 = "CONFIRMA?", RED
		task.delay(CONFIRM_SECONDS, function()
			if armed == until_ and control.Parent then
				control.Text, control.BackgroundColor3 = text, color
			end
		end)
	end)
end

local function nameOf(alien: any): string
	local species = Species.ById[alien.Species]
	return `{species.DisplayName} · {Rarities.ById[species.Rarity].DisplayName}`
end

local function row(parent: Instance, order: number, alien: any, weakest: any)
	local species = Species.ById[alien.Species]
	local rarityColor = Color3.fromHex(Rarities.ById[species.Rarity].Color)

	local card = Instance.new("Frame")
	card.Name = `Alien{alien.Id}`
	card.LayoutOrder = order
	card.Size = UDim2.new(1, 0, 0, ROW_HEIGHT)
	card.BackgroundColor3 = CARD
	card.BorderSizePixel = 0
	card.Parent = parent
	round(card, 10)

	local stripe = Instance.new("Frame")
	stripe.Size = UDim2.new(0, 6, 1, -16)
	stripe.Position = UDim2.fromOffset(8, 8)
	stripe.BackgroundColor3 = rarityColor
	stripe.BorderSizePixel = 0
	stripe.Parent = card
	round(stripe, 3)

	local title = label(card, nameOf(alien), 15, rarityColor)
	title.Position = UDim2.fromOffset(22, 8)
	title.Size = UDim2.new(1, -222, 0, 20)
	local rate = label(card, `{Format.Number(alien.GosmaPerSecond)} Gosma/s`, 13, Color3.new(1, 1, 1))
	rate.Position = UDim2.fromOffset(22, 30)
	rate.Size = UDim2.new(1, -222, 0, 18)

	local sell = button(card, "Sell", `VENDER\n+{Format.Number(alien.Value)}`, YELLOW)
	sell.AnchorPoint = Vector2.new(1, 0)
	sell.Position = UDim2.new(1, -104, 0, 8)
	sell.Size = UDim2.fromOffset(90, 46)
	confirmed(sell, function()
		NetClient.Send("BackpackSell", alien.Id)
	end)

	if not weakest then
		return
	end
	local swap = button(card, "Swap", "TROCAR", CYAN)
	swap.AnchorPoint = Vector2.new(1, 0)
	swap.Position = UDim2.new(1, -8, 0, 8)
	swap.Size = UDim2.fromOffset(90, 46)
	confirmed(swap, function()
		NetClient.Send("BackpackSwap", alien.Id, weakest.Id)
	end)

	local worse = weakest.GosmaPerSecond >= alien.GosmaPerSecond
	local leaving = `sai {Species.ById[weakest.Species].DisplayName}`
		.. ` ({Format.Number(weakest.GosmaPerSecond)}/s), vendido por +{Format.Number(weakest.Value)}`
	local detail = if worse then `Atenção: {leaving}, e rende igual ou mais!` else `Trocar: {leaving}`
	local note = label(card, detail, 12, if worse then ORANGE else Color3.fromRGB(180, 190, 210))
	note.Position = UDim2.fromOffset(22, 60)
	note.Size = UDim2.new(1, -30, 0, 18)
	note.TextScaled = true
	local limit = Instance.new("UITextSizeConstraint")
	limit.MaxTextSize = 12
	limit.Parent = note
end

function BackpackFullController:Start()
	local player = Players.LocalPlayer
	local gui = Instance.new("ScreenGui")
	gui.Name = "BackpackFullHud"
	gui.ResetOnSpawn = false
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	gui.DisplayOrder = 5
	gui.Parent = player:WaitForChild("PlayerGui")

	local panel: Frame? = nil
	local list: ScrollingFrame? = nil
	local openedAt: Vector3? = nil

	local function rootPosition(): Vector3?
		local character = player.Character
		local root = character and character:FindFirstChild("HumanoidRootPart")
		return if root and root:IsA("BasePart") then root.Position else nil
	end

	local function close()
		if panel then
			panel:Destroy()
		end
		panel, list, openedAt = nil, nil, nil
	end

	local function open(): ScrollingFrame
		if list then
			return list
		end
		local new = Instance.new("Frame")
		new.Name = "Window"
		new.AnchorPoint = Vector2.new(0.5, 0.5)
		new.Position = UDim2.fromScale(0.5, 0.5)
		new.Size = UDim2.new(0, 440, 0.94, 0)
		new.BackgroundColor3 = PANEL
		new.Active = true
		new.Parent = gui
		round(new, 14)
		local limit = Instance.new("UISizeConstraint")
		limit.MaxSize = Vector2.new(440, 380)
		limit.Parent = new
		local stroke = Instance.new("UIStroke")
		stroke.Color = ORANGE
		stroke.Thickness = 2
		stroke.Parent = new

		local title = label(new, "Base cheia!", 20, ORANGE)
		title.Position = UDim2.fromOffset(14, 8)
		title.Size = UDim2.new(1, -60, 0, 24)
		local subtitle = label(new, "Sem câmara livre. Venda ou troque:", 13, Color3.new(1, 1, 1))
		subtitle.Position = UDim2.fromOffset(14, 32)
		subtitle.Size = UDim2.new(1, -28, 0, 18)

		local exit = button(new, "Close", "X", RED)
		exit.AnchorPoint = Vector2.new(1, 0)
		exit.Position = UDim2.new(1, -8, 0, 8)
		exit.Size = UDim2.fromOffset(32, 30)
		exit.TextColor3 = Color3.new(1, 1, 1)
		exit.Activated:Connect(close)

		local rows = Instance.new("ScrollingFrame")
		rows.Name = "Rows"
		rows.Position = UDim2.fromOffset(10, 56)
		rows.Size = UDim2.new(1, -20, 1, -86)
		rows.BackgroundTransparency = 1
		rows.BorderSizePixel = 0
		rows.CanvasSize = UDim2.fromOffset(0, 0)
		rows.AutomaticCanvasSize = Enum.AutomaticSize.Y
		rows.ScrollingDirection = Enum.ScrollingDirection.Y
		rows.ScrollBarThickness = 5
		rows.Parent = new

		local footer = label(new, "Ou melhore a base no Laboratório: mais câmaras.", 12, CYAN)
		footer.Position = UDim2.new(0, 14, 1, -26)
		footer.Size = UDim2.new(1, -28, 0, 20)

		panel, list, openedAt = new, rows, rootPosition()
		return rows
	end

	NetClient.On("BackpackLeftovers", function(carried: any, weakest: any)
		if type(carried) ~= "table" or #carried == 0 then
			close()
			return
		end
		local rows = open()
		rows:ClearAllChildren()
		local layout = Instance.new("UIListLayout")
		layout.SortOrder = Enum.SortOrder.LayoutOrder
		layout.Padding = UDim.new(0, 6)
		layout.Parent = rows
		for index, alien in carried do
			row(rows, index, alien, weakest)
		end
	end)

	-- Saiu de perto do painel: a janela some.
	RunService.Heartbeat:Connect(function()
		local from, now = openedAt, rootPosition()
		if from and now and (now - from).Magnitude > BackpackConfig.ManageDistance / 2 then
			close()
		end
	end)
end

return BackpackFullController
