--!strict
-- Catálogo de Espécies (botão CATÁLOGO / tecla K): grade de espécies × estados, com o que ainda
-- não foi descoberto em cinza. Lê os atributos Catalog_<Especie> (um bit por estado).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")

local Mutations = require(ReplicatedStorage.Shared.Config.Mutations)
local Rarities = require(ReplicatedStorage.Shared.Config.Rarities)
local Species = require(ReplicatedStorage.Shared.Config.Species)
local Catalog = require(ReplicatedStorage.Shared.Logic.Catalog)
local Icons = require(script.Parent.Parent.UI.Icons)
local Kit = require(script.Parent.Parent.UI.Kit)
local MenuBar = require(script.Parent.Parent.UI.MenuBar)
local Modal = require(script.Parent.Parent.UI.Modal)
local Theme = require(script.Parent.Parent.UI.Theme)
local Window = require(script.Parent.Parent.UI.Window)

local Colors = Theme.Colors
local NAME_WIDTH = 128
local ROW_HEIGHT = 36
local TOTAL_WIDTH = 180
local HEADER_HEIGHT = 22

local player = Players.LocalPlayer

local CatalogController = {}

type Column = { Name: string, Color: Color3 }

local columns: { Column } = { { Name = "Normal", Color = Colors.Light } }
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
	return x, UDim2.new(share, -NAME_WIDTH * share - 3, 1, -8)
end

local function place(frame: GuiObject, index: number)
	local position, size = cellAt(index)
	frame.Position = position + UDim2.fromOffset(0, 4)
	frame.Size = size
end

local function fillRow(row: Frame, species: Species.Species)
	local mask = maskOf(species.Id)
	local name = row:FindFirstChild("Title") :: TextLabel
	name.Text = if mask > 0 then species.DisplayName else "???"
	for index, column in columns do
		local old = row:FindFirstChild(`Cell{index}`)
		if old then
			old:Destroy()
		end
		if Catalog.Has(mask, index) then
			local cell = Kit.Panel(row, `Cell{index}`, column.Color, Theme.Radius.Small)
			place(cell, index)
			local check = Icons.new(cell, "Check", UDim2.fromOffset(22, 22))
			check.AnchorPoint = Vector2.new(0.5, 0.5)
			check.Position = UDim2.fromScale(0.5, 0.5)
		else
			local cell = Kit.Label(row, `Cell{index}`, "?", Theme.TextSize.Body, Colors.TextMuted)
			cell.BackgroundTransparency = 0
			cell.BackgroundColor3 = Colors.SurfaceRaised
			cell.BorderSizePixel = 0
			Kit.Corner(cell, Theme.Radius.Small)
			place(cell, index)
		end
	end
end

function CatalogController:Start()
	local modal = Modal.new("CatalogWindow", player:WaitForChild("PlayerGui"))
	MenuBar.Add({
		Name = "CatalogButton",
		Id = "Catalog",
		Order = 3,
		Label = "CATÁLOGO",
		Color = Colors.Surface,
		Icon = "Book",
		Activated = modal.Toggle,
	})

	local panel = Window.new(
		modal.Gui,
		"Window",
		"Catálogo de Espécies",
		UDim2.new(0.94, 0, 1, -8),
		Vector2.new(660, 440)
	)
	panel.Close.Activated:Connect(modal.Close)
	panel.Title.Size = UDim2.new(1, -(Modal.CloseSize + 40 + TOTAL_WIDTH), 0, Modal.CloseSize)

	local total = Window.Text(panel.Root, "Total", "", Theme.TextSize.Small, Colors.TextMuted)
	total.TextXAlignment = Enum.TextXAlignment.Right
	total.AnchorPoint = Vector2.new(1, 0)
	total.Position = UDim2.new(1, -(Modal.CloseSize + 20), 0, panel.Title.Position.Y.Offset)
	total.Size = UDim2.fromOffset(TOTAL_WIDTH, Modal.CloseSize)

	-- O cabeçalho usa as mesmas folgas laterais da lista, para as colunas baterem.
	local header = Instance.new("Frame")
	header.Name = "Header"
	header.BackgroundTransparency = 1
	header.Position = UDim2.fromOffset(12, Window.ContentTop)
	header.Size = UDim2.new(1, -32, 0, HEADER_HEIGHT + 8)
	header.Parent = panel.Root
	for index, column in columns do
		local chip = Kit.Panel(header, column.Name, column.Color, Theme.Radius.Small)
		place(chip, index)
		local text = Kit.Label(chip, "Label", column.Name, Theme.TextSize.Tiny, Colors.Text)
		text.Size = UDim2.fromScale(1, 1)
		text.TextScaled = true
		local fit = Instance.new("UITextSizeConstraint")
		fit.MaxTextSize = Theme.TextSize.Tiny
		fit.Parent = text
	end

	local list = Window.List(panel.Root, Window.ContentTop + HEADER_HEIGHT + 10, 6)

	local rows: { [string]: Frame } = {}
	local function count()
		local found = 0
		for _, species in Species.List do
			found += Catalog.Count(maskOf(species.Id), #columns)
		end
		total.Text = `Descobertos {found}/{#Species.List * #columns}`
	end
	for _, species in Species.List do
		local tag = Color3.fromHex(Rarities.ById[species.Rarity].Color)
		local row = Window.Card(list, species.Id, species.Order, ROW_HEIGHT, tag)
		local name = Window.Text(row, "Title", "", Theme.TextSize.Small, Colors.Text)
		name.Position = UDim2.fromOffset(24, 0)
		name.Size = UDim2.new(0, NAME_WIDTH - 26, 1, 0)
		-- Os nomes compridos encolhem até o piso em vez de serem cortados.
		name.TextScaled = true
		local limit = Instance.new("UITextSizeConstraint")
		limit.MaxTextSize = Theme.TextSize.Small
		limit.MinTextSize = Theme.TextSize.Tiny
		limit.Parent = name
		rows[species.Id] = row
		fillRow(row, species)
		player:GetAttributeChangedSignal(`Catalog_{species.Id}`):Connect(function()
			fillRow(row, species)
			count()
		end)
	end
	count()

	UserInputService.InputBegan:Connect(function(input, processed)
		if not processed and input.KeyCode == Enum.KeyCode.K then
			modal.Toggle()
		end
	end)
end

return CatalogController
