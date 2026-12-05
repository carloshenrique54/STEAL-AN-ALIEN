--!strict
-- Cartinha de uma espécie dentro de uma janela: desenho à esquerda (ou o modelo 3D); à direita
-- raridade, família, produção, como capturar, a descrição e, vinda do Catálogo, os estados já
-- descobertos. Quem mostra cria o véu (UI/Modal).

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local AlienCards = require(ReplicatedStorage.Shared.Config.AlienCards)
local Encounter = require(ReplicatedStorage.Shared.Config.Encounter)
local Mutations = require(ReplicatedStorage.Shared.Config.Mutations)
local Rarities = require(ReplicatedStorage.Shared.Config.Rarities)
local Species = require(ReplicatedStorage.Shared.Config.Species)
local Catalog = require(ReplicatedStorage.Shared.Logic.Catalog)
local Format = require(ReplicatedStorage.Shared.Util.Format)
local Kit = require(script.Parent.Kit)
local Portrait = require(script.Parent.Portrait)
local Theme = require(script.Parent.Theme)
local Window = require(script.Parent.Window)

local Colors = Theme.Colors
local ART_SHARE = 0.42
-- Proporção das ilustrações (largura / altura).
local ART_RATIO = 0.8
local MARGIN = 14
local STATES_HEIGHT = 40

export type Card = {
	Panel: Window.Panel,
	-- A moldura do desenho, para a animação saber onde ela fica.
	Art: Frame,
	-- Os blocos de texto, na ordem em que entram.
	Blocks: { GuiObject },
}

local AlienCard = {}

AlienCard.Ratio = ART_RATIO

-- Texto que quebra linha e encolhe até o piso do celular para caber.
local function paragraph(parent: Instance, name: string, content: string, size: number): TextLabel
	local label = Kit.Label(parent, name, content, size, Colors.Text)
	label.TextWrapped = true
	label.TextScaled = true
	local fit = Instance.new("UITextSizeConstraint")
	fit.MaxTextSize = size
	fit.MinTextSize = Theme.TextSize.Tiny
	fit.Parent = label
	return label
end

local function colorOf(speciesId: string): Color3
	return Color3.fromHex(Rarities.ById[Species.ById[speciesId].Rarity].Color)
end

AlienCard.ColorOf = colorOf

-- O desenho dentro de `frame`: a ilustração, ou o modelo 3D de quem ainda não tem.
function AlienCard.Picture(frame: GuiObject, speciesId: string)
	local image = AlienCards[speciesId].Image
	if image == "" then
		Portrait.new(frame, speciesId, false)
		return
	end
	local picture = Instance.new("ImageLabel")
	picture.Name = "Picture"
	picture.BackgroundTransparency = 1
	picture.Position = UDim2.fromOffset(5, 5)
	picture.Size = UDim2.new(1, -10, 1, -10)
	picture.ScaleType = Enum.ScaleType.Crop
	picture.Image = image
	Kit.Corner(picture, Theme.Radius.Small)
	picture.Parent = frame
end

local function art(parent: Frame, speciesId: string): Frame
	local slot = Instance.new("Frame")
	slot.Name = "ArtSlot"
	slot.BackgroundTransparency = 1
	slot.Position = UDim2.fromOffset(MARGIN, Window.ContentTop)
	slot.Size = UDim2.new(ART_SHARE, -MARGIN, 1, -(Window.ContentTop + MARGIN))
	slot.Parent = parent

	local frame = Kit.Panel(slot, "Art", colorOf(speciesId), Theme.Radius.Large)
	frame.AnchorPoint = Vector2.new(0.5, 0.5)
	frame.Position = UDim2.fromScale(0.5, 0.5)
	frame.Size = UDim2.fromScale(1, 1)
	local ratio = Instance.new("UIAspectRatioConstraint")
	ratio.AspectRatio = ART_RATIO
	ratio.Parent = frame
	AlienCard.Picture(frame, speciesId)
	return frame
end

-- Uma etiqueta por estado (normal e mutações): colorida se já foi descoberto.
local function states(parent: Frame, mask: number)
	local names = { { Name = "Normal", Color = Colors.Light } }
	for _, mutation in Mutations.List do
		table.insert(names, { Name = mutation.DisplayName, Color = Color3.fromHex(mutation.Color) })
	end
	local holder = Instance.new("Frame")
	holder.Name = "States"
	holder.BackgroundTransparency = 1
	holder.AnchorPoint = Vector2.new(0, 1)
	holder.Position = UDim2.fromScale(0, 1)
	holder.Size = UDim2.new(1, 0, 0, STATES_HEIGHT)
	local grid = Instance.new("UIGridLayout")
	grid.CellPadding = UDim2.fromOffset(4, 4)
	grid.CellSize = UDim2.new(0.25, -3, 0.5, -2)
	grid.SortOrder = Enum.SortOrder.LayoutOrder
	grid.Parent = holder
	for index, state in names do
		local found = Catalog.Has(mask, index)
		local chip = Instance.new("TextLabel")
		chip.Name = `State{index}`
		chip.LayoutOrder = index
		chip.BorderSizePixel = 0
		chip.BackgroundColor3 = if found then state.Color else Colors.SurfaceRaised
		chip.Font = Theme.Font
		chip.TextColor3 = if found then Colors.Text else Colors.TextMuted
		chip.Text = if found then state.Name else "?"
		chip.TextScaled = true
		local fit = Instance.new("UITextSizeConstraint")
		fit.MaxTextSize = Theme.TextSize.Tiny
		fit.Parent = chip
		Kit.Corner(chip, Theme.Radius.Small)
		chip.Parent = holder
	end
	holder.Parent = parent
end

function AlienCard.Has(speciesId: string): boolean
	return AlienCards[speciesId] ~= nil
end

-- Monta a carta em `parent`; quem a usa liga o botão de fechar. `mask` são os estados descobertos
-- (Logic/Catalog), quando a carta deve mostrá-los.
function AlienCard.new(parent: Instance, speciesId: string, mask: number?): Card
	local card = AlienCards[speciesId]
	local species = Species.ById[speciesId]
	local rarity = Rarities.ById[species.Rarity]
	local color = colorOf(speciesId)

	local panel =
		Window.new(parent, "AlienCard", species.DisplayName, UDim2.new(0.94, 0, 1, -8), Vector2.new(560, 360))
	local frame = art(panel.Root, speciesId)

	local side = Instance.new("Frame")
	side.Name = "Side"
	side.BackgroundTransparency = 1
	side.Position = UDim2.new(ART_SHARE, MARGIN, 0, Window.ContentTop)
	side.Size = UDim2.new(1 - ART_SHARE, -MARGIN * 2, 1, -(Window.ContentTop + MARGIN))
	side.Parent = panel.Root

	local chip = Kit.Panel(side, "Rarity", color, Theme.Radius.Small)
	chip.Size = UDim2.new(1, 0, 0, 26)
	local chipText =
		Kit.Label(chip, "Label", string.upper(rarity.DisplayName), Theme.TextSize.Small, Colors.Light)
	chipText.Size = UDim2.fromScale(1, 1)
	Kit.Inked(chipText)

	local facts = Window.Text(
		side,
		"Facts",
		`{card.Family} · {Format.Number(species.GosmaPerSecond)} Gosma/s`,
		Theme.TextSize.Small,
		Colors.TextMuted
	)
	facts.Position = UDim2.fromOffset(0, 34)
	facts.Size = UDim2.new(1, 0, 0, 18)

	local tip = Kit.Panel(side, "Tip", Colors.Warning, Theme.Radius.Small)
	tip.Position = UDim2.fromOffset(0, 60)
	tip.Size = UDim2.fromScale(1, 0.24)
	local tipText = paragraph(tip, "Label", Encounter.Tips[species.Behavior] or "", Theme.TextSize.Body)
	tipText.Position = UDim2.fromOffset(8, 4)
	tipText.Size = UDim2.new(1, -16, 1, -8)

	local below = if mask then STATES_HEIGHT + 6 else 0
	local description = paragraph(side, "Description", card.Description, Theme.TextSize.Body)
	description.Position = UDim2.new(0, 0, 0.24, 68)
	description.Size = UDim2.new(1, 0, 0.76, -(68 + below))
	description.TextXAlignment = Enum.TextXAlignment.Left
	description.TextYAlignment = Enum.TextYAlignment.Top
	if mask then
		states(side, mask)
	end

	return { Panel = panel, Art = frame, Blocks = { chip, facts, tip, description } }
end

return AlienCard
