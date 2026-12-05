--!strict
-- Catálogo de Espécies (botão CATÁLOGO / tecla K): grade de espécies × estados, com o que ainda
-- não foi descoberto em silhueta. Lê os atributos Catalog_<Especie> (um bit por estado).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")

local Mutations = require(ReplicatedStorage.Shared.Config.Mutations)
local Rarities = require(ReplicatedStorage.Shared.Config.Rarities)
local Species = require(ReplicatedStorage.Shared.Config.Species)
local Catalog = require(ReplicatedStorage.Shared.Logic.Catalog)
local InputMode = require(script.Parent.Parent.State.InputMode)
local Widgets = require(script.Parent.Parent.UI.Widgets)

local Colors = Widgets.Colors
local NAME_WIDTH = 132
local ROW_HEIGHT = 34
local HIDDEN = Color3.fromRGB(12, 14, 22)

local player = Players.LocalPlayer

local CatalogController = {}

type Column = { Name: string, Color: Color3 }

local columns: { Column } = { { Name = "Normal", Color = Color3.fromRGB(235, 240, 250) } }
for _, mutation in Mutations.List do
	table.insert(columns, { Name = mutation.DisplayName, Color = Color3.fromHex(mutation.Color) })
end

local function maskOf(speciesId: string): number
	local value = player:GetAttribute(`Catalog_{speciesId}`)
	return if type(value) == "number" then value else 0
end

-- Posição e largura da coluna `index`, dividindo o que sobra depois do nome.
local function cellAt(index: number): (UDim2, UDim2)
	local share = 1 / #columns
	local x = UDim2.new((index - 1) * share, NAME_WIDTH * (1 - (index - 1) * share), 0, 0)
	return x, UDim2.new(share, -NAME_WIDTH * share - 3, 1, -4)
end

local function fillRow(row: Frame, species: Species.Species)
	row:ClearAllChildren()
	local mask = maskOf(species.Id)
	local rarity = Rarities.ById[species.Rarity]
	local known = mask > 0
	local name =
		Widgets.FitLabel(row, if known then species.DisplayName else "???", 14, Color3.fromHex(rarity.Color))
	name.Position = UDim2.fromOffset(6, 0)
	name.Size = UDim2.new(0, NAME_WIDTH - 10, 1, 0)
	for index, column in columns do
		local found = Catalog.Has(mask, index)
		local cell = Instance.new("TextLabel")
		local position, size = cellAt(index)
		cell.Position = position + UDim2.fromOffset(0, 2)
		cell.Size = size
		cell.BackgroundColor3 = if found then column.Color else HIDDEN
		cell.BorderSizePixel = 0
		cell.Font = Enum.Font.FredokaOne
		cell.TextSize = 16
		cell.TextColor3 = if found then Colors.Panel else Colors.Disabled
		cell.Text = if found then "✓" else "?"
		cell.Parent = row
		Widgets.Round(cell, 6)
	end
end

function CatalogController:Start()
	local gui = Instance.new("ScreenGui")
	gui.Name = "CatalogHud"
	gui.ResetOnSpawn = false
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	gui.DisplayOrder = 5
	gui.Parent = player:WaitForChild("PlayerGui")

	local openButton = Widgets.Button(gui, "CatalogButton", "CATÁLOGO", Colors.Cyan)
	-- Na linha da LOJA (ver BaitController).
	openButton.Position = UDim2.fromOffset(82, 104)
	openButton.Size = UDim2.fromOffset(84, 36)
	openButton.TextSize = 14
	InputMode.Observe(function(touch)
		openButton.Visible = touch
	end)

	local window = Instance.new("Frame")
	window.Name = "Window"
	window.AnchorPoint = Vector2.new(0.5, 0.5)
	window.Position = UDim2.fromScale(0.5, 0.5)
	window.Size = UDim2.fromScale(0.94, 0.94)
	window.BackgroundColor3 = Colors.Panel
	window.Active = true
	window.Visible = false
	window.Parent = gui
	Widgets.Round(window, 14)
	local limit = Instance.new("UISizeConstraint")
	limit.MaxSize = Vector2.new(660, 440)
	limit.Parent = window

	local title = Widgets.Label(window, "Catálogo de Espécies", 20, Colors.Cyan)
	title.Position = UDim2.fromOffset(14, 8)
	title.Size = UDim2.new(0.6, 0, 0, 24)
	local total = Widgets.Label(window, "", 15, Colors.Yellow)
	total.TextXAlignment = Enum.TextXAlignment.Right
	total.AnchorPoint = Vector2.new(1, 0)
	total.Position = UDim2.new(1, -52, 0, 10)
	total.Size = UDim2.fromOffset(180, 20)
	local close = Widgets.Button(window, "Close", "X", Colors.Red)
	close.AnchorPoint = Vector2.new(1, 0)
	close.Position = UDim2.new(1, -8, 0, 6)
	close.Size = UDim2.fromOffset(32, 28)
	close.TextColor3 = Color3.new(1, 1, 1)

	local header = Instance.new("Frame")
	header.BackgroundTransparency = 1
	header.Position = UDim2.fromOffset(8, 38)
	header.Size = UDim2.new(1, -22, 0, 20)
	header.Parent = window
	for index, column in columns do
		local head = Widgets.FitLabel(header, column.Name, 12, column.Color)
		head.TextXAlignment = Enum.TextXAlignment.Center
		head.TextTruncate = Enum.TextTruncate.None
		local position, size = cellAt(index)
		head.Position = position
		head.Size = size
	end

	local list = Instance.new("ScrollingFrame")
	list.Position = UDim2.fromOffset(8, 60)
	list.Size = UDim2.new(1, -16, 1, -68)
	list.BackgroundTransparency = 1
	list.BorderSizePixel = 0
	list.CanvasSize = UDim2.fromOffset(0, 0)
	list.AutomaticCanvasSize = Enum.AutomaticSize.Y
	list.ScrollingDirection = Enum.ScrollingDirection.Y
	list.ScrollBarThickness = 6
	list.Parent = window
	local layout = Instance.new("UIListLayout")
	layout.SortOrder = Enum.SortOrder.LayoutOrder
	layout.Parent = list

	local rows: { [string]: Frame } = {}
	local function count()
		local found = 0
		for _, species in Species.List do
			found += Catalog.Count(maskOf(species.Id), #columns)
		end
		total.Text = `Descobertos {found}/{#Species.List * #columns}`
	end
	for _, species in Species.List do
		local row = Instance.new("Frame")
		row.Name = species.Id
		row.LayoutOrder = species.Order
		-- A folga à direita é a da barra de rolagem; o cabeçalho usa a mesma.
		row.Size = UDim2.new(1, -6, 0, ROW_HEIGHT)
		row.BackgroundTransparency = 1
		row.Parent = list
		rows[species.Id] = row
		fillRow(row, species)
		player:GetAttributeChangedSignal(`Catalog_{species.Id}`):Connect(function()
			fillRow(row, species)
			count()
		end)
	end
	count()

	local function toggle()
		window.Visible = not window.Visible
	end
	openButton.Activated:Connect(toggle)
	close.Activated:Connect(toggle)
	UserInputService.InputBegan:Connect(function(input, processed)
		if not processed and input.KeyCode == Enum.KeyCode.K then
			toggle()
		end
	end)
end

return CatalogController
