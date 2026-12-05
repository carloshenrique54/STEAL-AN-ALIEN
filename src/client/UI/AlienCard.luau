--!strict
-- Cartinha de uma espécie dentro de uma janela: desenho à esquerda; à direita raridade, família,
-- produção, como capturar e a descrição. Quem mostra cria o véu (UI/Modal).

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local AlienCards = require(ReplicatedStorage.Shared.Config.AlienCards)
local Encounter = require(ReplicatedStorage.Shared.Config.Encounter)
local Rarities = require(ReplicatedStorage.Shared.Config.Rarities)
local Species = require(ReplicatedStorage.Shared.Config.Species)
local Format = require(ReplicatedStorage.Shared.Util.Format)
local Kit = require(script.Parent.Kit)
local Theme = require(script.Parent.Theme)
local Window = require(script.Parent.Window)

local Colors = Theme.Colors
local ART_SHARE = 0.42
-- Proporção das ilustrações (largura / altura).
local ART_RATIO = 0.8
local MARGIN = 14

local AlienCard = {}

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

local function art(parent: Frame, image: string, color: Color3)
	local slot = Instance.new("Frame")
	slot.Name = "ArtSlot"
	slot.BackgroundTransparency = 1
	slot.Position = UDim2.fromOffset(MARGIN, Window.ContentTop)
	slot.Size = UDim2.new(ART_SHARE, -MARGIN, 1, -(Window.ContentTop + MARGIN))
	slot.Parent = parent

	local frame = Kit.Panel(slot, "Art", color, Theme.Radius.Large)
	frame.AnchorPoint = Vector2.new(0.5, 0.5)
	frame.Position = UDim2.fromScale(0.5, 0.5)
	frame.Size = UDim2.fromScale(1, 1)
	local ratio = Instance.new("UIAspectRatioConstraint")
	ratio.AspectRatio = ART_RATIO
	ratio.Parent = frame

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

function AlienCard.Has(speciesId: string): boolean
	return AlienCards[speciesId] ~= nil
end

-- Monta a carta em `parent` e devolve a janela, para quem a usa ligar o botão de fechar.
function AlienCard.new(parent: Instance, speciesId: string): Window.Panel
	local card = AlienCards[speciesId]
	local species = Species.ById[speciesId]
	local rarity = Rarities.ById[species.Rarity]
	local color = Color3.fromHex(rarity.Color)

	local panel =
		Window.new(parent, "AlienCard", species.DisplayName, UDim2.new(0.94, 0, 1, -8), Vector2.new(560, 360))
	local drawn = card.Image ~= ""
	if drawn then
		art(panel.Root, card.Image, color)
	end

	local side = Instance.new("Frame")
	side.Name = "Side"
	side.BackgroundTransparency = 1
	local share = if drawn then ART_SHARE else 0
	side.Position = UDim2.new(share, MARGIN, 0, Window.ContentTop)
	side.Size = UDim2.new(1 - share, -MARGIN * 2, 1, -(Window.ContentTop + MARGIN))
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
	tip.Size = UDim2.fromScale(1, 0.3)
	local tipText = paragraph(tip, "Label", Encounter.Tips[species.Behavior] or "", Theme.TextSize.Body)
	tipText.Position = UDim2.fromOffset(8, 5)
	tipText.Size = UDim2.new(1, -16, 1, -10)

	local description = paragraph(side, "Description", card.Description, Theme.TextSize.Body)
	description.Position = UDim2.new(0, 0, 0.3, 70)
	description.Size = UDim2.new(1, 0, 0.7, -70)
	description.TextXAlignment = Enum.TextXAlignment.Left
	description.TextYAlignment = Enum.TextYAlignment.Top

	return panel
end

return AlienCard
