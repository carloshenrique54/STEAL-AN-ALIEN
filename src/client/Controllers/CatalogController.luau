--!strict
-- Catálogo de Espécies, aba do relógio (tecla K): progresso e uma grade de figuras. Espécie não
-- descoberta é sombra; os pontos mostram os estados (normal e mutações). Tocar numa descoberta
-- abre a carta dela. Lê os atributos Catalog_<Especie> (um bit por estado).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Mutations = require(ReplicatedStorage.Shared.Config.Mutations)
local Species = require(ReplicatedStorage.Shared.Config.Species)
local Catalog = require(ReplicatedStorage.Shared.Logic.Catalog)
local AlienCard = require(script.Parent.Parent.UI.AlienCard)
local Kit = require(script.Parent.Parent.UI.Kit)
local Portrait = require(script.Parent.Parent.UI.Portrait)
local Theme = require(script.Parent.Parent.UI.Theme)
local Watch = require(script.Parent.Parent.UI.Watch)

local Colors = Theme.Colors
local HEADER = 40
local CELL_HEIGHT = 112
local ART_HEIGHT = 70
local COLUMNS = 4
local DOT = 7

local player = Players.LocalPlayer

local CatalogController = {}

local stateColors = { Colors.Accent }
for _, mutation in Mutations.List do
	table.insert(stateColors, Color3.fromHex(mutation.Color))
end

local function maskOf(speciesId: string): number
	local value = player:GetAttribute(`Catalog_{speciesId}`)
	return if type(value) == "number" then value else 0
end

local function totals(): (number, number)
	local species, states = 0, 0
	for _, item in Species.List do
		local mask = maskOf(item.Id)
		if mask > 0 then
			species += 1
		end
		states += Catalog.Count(mask, #stateColors)
	end
	return species, states
end

local function showCard(speciesId: string)
	local overlay = Watch.Overlay()
	overlay:ClearAllChildren()
	local veil = Instance.new("TextButton")
	veil.Name = "CardVeil"
	veil.AutoButtonColor = false
	veil.Text = ""
	veil.BorderSizePixel = 0
	veil.BackgroundColor3 = Color3.new(0, 0, 0)
	veil.BackgroundTransparency = 0.4
	veil.Size = UDim2.fromScale(1, 1)
	veil.Parent = overlay
	local card = AlienCard.new(overlay, speciesId, maskOf(speciesId))
	local function close()
		overlay:ClearAllChildren()
	end
	veil.Activated:Connect(close)
	card.Panel.Close.Activated:Connect(close)
end

local function fill(button: Kit.Button, species: Species.Species)
	local face = button.Face
	face:ClearAllChildren()
	Kit.Corner(face, Theme.Radius.Small)
	Kit.Outline(face)
	local mask = maskOf(species.Id)
	local found = mask > 0

	local art = Kit.Panel(face, "Art", Colors.SurfaceRaised, Theme.Radius.Small)
	if found then
		art.BackgroundColor3 = AlienCard.ColorOf(species.Id)
	end
	art.Position = UDim2.fromOffset(5, 5)
	art.Size = UDim2.new(1, -10, 0, ART_HEIGHT - 10)
	Portrait.new(art, species.Id, not found)

	local name = Kit.Label(
		face,
		"Name",
		if found then species.DisplayName else "???",
		Theme.TextSize.Small,
		Colors.Text
	)
	name.Position = UDim2.fromOffset(4, ART_HEIGHT - 3)
	name.Size = UDim2.new(1, -8, 0, 18)
	name.TextScaled = true
	local limit = Instance.new("UITextSizeConstraint")
	limit.MaxTextSize = Theme.TextSize.Small
	limit.MinTextSize = Theme.TextSize.Tiny
	limit.Parent = name

	local dots = Instance.new("Frame")
	dots.Name = "States"
	dots.BackgroundTransparency = 1
	dots.AnchorPoint = Vector2.new(0, 1)
	dots.Position = UDim2.new(0, 0, 1, -5)
	dots.Size = UDim2.new(1, 0, 0, DOT)
	local row = Instance.new("UIListLayout")
	row.FillDirection = Enum.FillDirection.Horizontal
	row.HorizontalAlignment = Enum.HorizontalAlignment.Center
	row.SortOrder = Enum.SortOrder.LayoutOrder
	row.Padding = UDim.new(0, 3)
	row.Parent = dots
	for index, color in stateColors do
		local dot = Instance.new("Frame")
		dot.LayoutOrder = index
		dot.BorderSizePixel = 0
		dot.Size = UDim2.fromOffset(DOT, DOT)
		dot.BackgroundColor3 = if Catalog.Has(mask, index) then color else Colors.SurfaceRaised
		Kit.Corner(dot, Theme.Radius.Round)
		Kit.Outline(dot, 1)
		dot.Parent = dots
	end
	dots.Parent = face
end

local function build(content: Frame): Watch.View
	local count = Kit.Label(content, "Count", "", Theme.TextSize.Small, Colors.Text)
	count.Size = UDim2.new(1, 0, 0, 18)
	count.TextXAlignment = Enum.TextXAlignment.Left

	local track = Kit.Panel(content, "Progress", Colors.Light, Theme.Radius.Round)
	track.Position = UDim2.fromOffset(2, 22)
	track.Size = UDim2.new(1, -4, 0, 10)
	local bar = Instance.new("Frame")
	bar.Name = "Bar"
	bar.BorderSizePixel = 0
	bar.BackgroundColor3 = Colors.Positive
	Kit.Corner(bar, Theme.Radius.Round)
	bar.Parent = track

	local list = Instance.new("ScrollingFrame")
	list.Name = "Species"
	list.BackgroundTransparency = 1
	list.BorderSizePixel = 0
	list.Position = UDim2.fromOffset(0, HEADER)
	list.Size = UDim2.new(1, 0, 1, -HEADER - 4)
	list.CanvasSize = UDim2.fromOffset(0, 0)
	list.AutomaticCanvasSize = Enum.AutomaticSize.Y
	list.ScrollingDirection = Enum.ScrollingDirection.Y
	list.ScrollBarThickness = 6
	list.ScrollBarImageColor3 = Colors.TextMuted
	local grid = Instance.new("UIGridLayout")
	grid.CellSize = UDim2.new(1 / COLUMNS, -8, 0, CELL_HEIGHT)
	grid.CellPadding = UDim2.fromOffset(8, 8)
	grid.SortOrder = Enum.SortOrder.LayoutOrder
	grid.Parent = list
	local padding = Instance.new("UIPadding")
	padding.PaddingLeft = UDim.new(0, 4)
	padding.PaddingRight = UDim.new(0, 10)
	padding.PaddingTop = UDim.new(0, 4)
	padding.PaddingBottom = UDim.new(0, 4)
	padding.Parent = list
	list.Parent = content

	local function summary()
		local species, states = totals()
		count.Text =
			`{species} de {#Species.List} espécies · {states} de {#Species.List * #stateColors} estados`
		bar.Size = UDim2.fromScale(species / #Species.List, 1)
	end

	for _, species in Species.List do
		local button = Kit.Button(list, species.Id, Colors.Light, Theme.Radius.Small)
		button.Root.LayoutOrder = species.Order
		fill(button, species)
		button.Root.Activated:Connect(function()
			if maskOf(species.Id) > 0 then
				showCard(species.Id)
			else
				Watch.Say("Esse a gente ainda não pegou, chefe.")
			end
		end)
		player:GetAttributeChangedSignal(`Catalog_{species.Id}`):Connect(function()
			fill(button, species)
			summary()
		end)
	end
	summary()

	return {
		Opened = summary,
		Bip = function()
			local species = totals()
			local missing = #Species.List - species
			if missing == 0 then
				return "Coleção completa de espécies, chefe!"
			end
			return `Faltam {missing} espécies. Toque numa para ver a carta.`
		end,
	}
end

function CatalogController:Start()
	Watch.Add({ Id = "Catalog", Label = "CATÁLOGO", Order = 1, Build = build })
end

return CatalogController
