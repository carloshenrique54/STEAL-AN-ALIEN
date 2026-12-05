--!strict
-- Cartinha de uma espécie, no desenho aprovado pelo usuário: placa escura de colecionável, aba
-- grande com o nome, ilustração (ou o modelo 3D) numa moldura na cor do alien e a ficha ao lado
-- com raridade, família, dica de captura, descrição e os estados descobertos. É desenhada num
-- tamanho fixo e escalada para caber na tela. Quem mostra cria o véu (UI/Modal).

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local AlienCards = require(ReplicatedStorage.Shared.Config.AlienCards)
local Encounter = require(ReplicatedStorage.Shared.Config.Encounter)
local Mutations = require(ReplicatedStorage.Shared.Config.Mutations)
local Rarities = require(ReplicatedStorage.Shared.Config.Rarities)
local Species = require(ReplicatedStorage.Shared.Config.Species)
local AlienRig = require(ReplicatedStorage.Shared.Logic.AlienRig)
local Catalog = require(ReplicatedStorage.Shared.Logic.Catalog)
local Format = require(ReplicatedStorage.Shared.Util.Format)
local Icons = require(script.Parent.Icons)
local Kit = require(script.Parent.Kit)
local Portrait = require(script.Parent.Portrait)
local Theme = require(script.Parent.Theme)

local Colors = Theme.Colors

local BACKGROUND = Color3.fromRGB(30, 33, 62)
local SHEET = Color3.fromRGB(56, 58, 82)
local SLOT = Color3.fromRGB(38, 40, 62)
local SOFT = Color3.fromRGB(214, 220, 238)
local FAINT = Color3.fromRGB(128, 136, 168)
local WORD = "#7FD4FF"

-- Tamanho do desenho; a escala o ajusta à tela.
local WIDTH, HEIGHT = 600, 376
local MAX_SCALE = 1.3
local MARGIN = 10
local ART_X, ART_Y, ART_WIDTH, ART_HEIGHT = 14, 78, 258, 286
local SHEET_X, SHEET_Y, SHEET_WIDTH, SHEET_HEIGHT = 284, 66, 302, 298
local INNER = SHEET_WIDTH - 20

-- Enfeite apagado na dica, conforme a captura.
local MARKS: { [string]: string } = {
	Dorminhoco = "zZZ",
	Corredor = ">>>",
	Saltador = "^ ^",
	Brutamontes = "!!!",
	Teleportador = "? ?",
	Flutuante = "~ ~",
}

export type Card = {
	Panel: { Root: Frame, Close: TextButton },
	-- A moldura do desenho, para a animação saber onde ela fica.
	Art: Frame,
	-- Os blocos de texto, na ordem em que entram.
	Blocks: { GuiObject },
}

local AlienCard = {}

AlienCard.Ratio = ART_WIDTH / ART_HEIGHT
AlienCard.Background = BACKGROUND

-- A cor do alien: a própria, ou a da raridade (clareada quando é escura demais para o fundo).
function AlienCard.ColorOf(speciesId: string): Color3
	local rig = AlienRig.Get(speciesId)
	local rarity = Rarities.ById[Species.ById[speciesId].Rarity]
	local color = Color3.fromHex(rig and rig.Tint or rarity.Color)
	local _, _, value = color:ToHSV()
	return if value < 0.3 then Color3.fromRGB(150, 110, 255) else color
end

local function box(parent: Instance, name: string, x: number, y: number, width: number, height: number): Frame
	local frame = Instance.new("Frame")
	frame.Name = name
	frame.BackgroundTransparency = 1
	frame.BorderSizePixel = 0
	frame.Position = UDim2.fromOffset(x, y)
	frame.Size = UDim2.fromOffset(width, height)
	frame.Parent = parent
	return frame
end

local function plate(frame: Frame, color: Color3, radius: number, edge: Color3?, thickness: number?)
	frame.BackgroundTransparency = 0
	frame.BackgroundColor3 = color
	Kit.Corner(frame, UDim.new(0, radius))
	local stroke = Kit.Outline(frame, thickness or Theme.Stroke.Thick)
	if edge then
		stroke.Color = edge
	end
end

-- Enfeite sem contorno: bolinha, losango ou barra.
local function shape(
	parent: Instance,
	x: number,
	y: number,
	width: number,
	height: number,
	color: Color3,
	transparency: number,
	round: number,
	turn: number?
): Frame
	local frame = Instance.new("Frame")
	frame.AnchorPoint = Vector2.new(0.5, 0.5)
	frame.Position = UDim2.fromOffset(x, y)
	frame.Size = UDim2.fromOffset(width, height)
	frame.BackgroundColor3 = color
	frame.BackgroundTransparency = transparency
	frame.BorderSizePixel = 0
	frame.Rotation = turn or 0
	if round > 0 then
		Kit.Corner(frame, UDim.new(round, 0))
	end
	frame.Parent = parent
	return frame
end

-- Texto que encolhe para caber, até o piso do celular.
local function words(parent: Instance, name: string, content: string, size: number, color: Color3): TextLabel
	local label = Kit.Label(parent, name, content, size, color)
	label.TextWrapped = true
	label.TextScaled = true
	local fit = Instance.new("UITextSizeConstraint")
	fit.MaxTextSize = size
	fit.MinTextSize = Theme.TextSize.Tiny
	fit.Parent = label
	return label
end

local function placed(label: TextLabel, x: number, y: number, width: number, height: number): TextLabel
	label.Position = UDim2.fromOffset(x, y)
	label.Size = UDim2.fromOffset(width, height)
	label.TextXAlignment = Enum.TextXAlignment.Left
	return label
end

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
	picture.Position = UDim2.fromOffset(6, 6)
	picture.Size = UDim2.new(1, -12, 1, -12)
	picture.ScaleType = Enum.ScaleType.Crop
	picture.Image = image
	Kit.Corner(picture, Theme.Radius.Small)
	picture.Parent = frame
end

-- Faixas inclinadas, rochas e luzes atrás de tudo. O CanvasGroup recorta no canto da placa.
local function backdrop(root: Frame, color: Color3)
	local group = Instance.new("CanvasGroup")
	group.Name = "Backdrop"
	group.BackgroundTransparency = 1
	group.Size = UDim2.fromScale(1, 1)
	Kit.Corner(group, Theme.Radius.Large)
	shape(group, 395, 30, 26, 200, color, 0.88, 0, 40)
	shape(group, 440, 30, 14, 200, color, 0.92, 0, 40)
	shape(group, 150, 380, 40, 220, color, 0.93, 0, 40)
	shape(group, 320, 30, 46, 24, Colors.Line, 0.6, 0.5)
	shape(group, 362, 18, 8, 8, color, 0.5, 0.5)
	shape(group, 500, 44, 12, 12, SOFT, 0.85, 0.5)
	shape(group, 520, 22, 7, 7, SOFT, 0.8, 0.5)
	group.Parent = root
end

local function header(root: Frame, speciesId: string, color: Color3)
	local tab = box(root, "Header", MARGIN, 8, 340, 62)
	plate(tab, SLOT, 16, color)

	local badge = box(tab, "Face", 8, 7, 48, 48)
	plate(badge, BACKGROUND, 24, color, Theme.Stroke.Thin)
	Portrait.new(badge, speciesId, false)

	local name = words(tab, "Name", Species.ById[speciesId].DisplayName, 42, Colors.Light)
	placed(name, 66, 7, 220, 48)
	Kit.Inked(name)

	shape(tab, 301, 31, 8, 54, color, 0, 0.3, 24)
	shape(tab, 318, 31, 8, 54, color, 0.35, 0.3, 24)
end

local function illustration(root: Frame, speciesId: string, color: Color3): Frame
	local frame = box(root, "Art", ART_X, ART_Y, ART_WIDTH, ART_HEIGHT)
	plate(frame, color, 18)
	-- Um segundo traço claro por dentro dá o brilho da moldura.
	local glow = box(frame, "Glow", 3, 3, ART_WIDTH - 6, ART_HEIGHT - 6)
	Kit.Corner(glow, UDim.new(0, 15))
	local stroke = Kit.Outline(glow, Theme.Stroke.Thin)
	stroke.Color = color:Lerp(Colors.Light, 0.6)
	AlienCard.Picture(frame, speciesId)
	return frame
end

local function paw(parent: Instance, x: number, y: number)
	shape(parent, x, y + 7, 20, 17, SOFT, 0.85, 0.5)
	for _, toe in { { -13, -4 }, { -5, -12 }, { 5, -12 }, { 13, -4 } } do
		shape(parent, x + toe[1], y + toe[2], 8, 10, SOFT, 0.85, 0.5)
	end
end

local function rarityChip(sheet: Frame, speciesId: string): Frame
	local rarity = Rarities.ById[Species.ById[speciesId].Rarity]
	local chip = box(sheet, "Rarity", 10, 10, 196, 30)
	plate(chip, SLOT, 15, Color3.fromHex(rarity.Color), Theme.Stroke.Thin)
	shape(chip, 22, 15, 12, 12, Colors.Light, 0, 0, 45)
	local text = words(chip, "Label", string.upper(rarity.DisplayName), 18, Colors.Light)
	placed(text, 42, 4, 146, 22)
	Kit.Inked(text)
	return chip
end

local function family(sheet: Frame, speciesId: string): Frame
	local species = Species.ById[speciesId]
	local row = box(sheet, "Facts", 10, 46, INNER, 28)
	plate(row, SLOT, 10, nil, Theme.Stroke.Thin)
	local drop = Icons.new(row, "Drop", UDim2.fromOffset(22, 22))
	drop.Position = UDim2.fromOffset(8, 3)
	local text = words(
		row,
		"Label",
		`{AlienCards[speciesId].Family}  •  {Format.Number(species.GosmaPerSecond)} Gosma/s`,
		15,
		SOFT
	)
	placed(text, 40, 4, INNER - 48, 20)
	return row
end

local function tip(sheet: Frame, speciesId: string): Frame
	local species = Species.ById[speciesId]
	local card = box(sheet, "Tip", 10, 80, INNER, 62)
	plate(card, Colors.Warning, 12)

	local mark = words(card, "Mark", MARKS[species.Behavior] or "", 30, Colors.Text)
	mark.Position = UDim2.fromOffset(INNER - 62, 12)
	mark.Size = UDim2.fromOffset(54, 36)
	mark.TextTransparency = 0.75
	mark.Rotation = -14

	local bang = box(card, "Bang", 9, 9, 26, 26)
	plate(bang, Color3.fromRGB(150, 92, 12), 13, nil, Theme.Stroke.Thin)
	local sign = Kit.Label(bang, "Label", "!", 20, Colors.Warning)
	sign.Size = UDim2.fromScale(1, 1)

	local text = words(card, "Label", Encounter.Tips[species.Behavior] or "", 16, Colors.Text)
	placed(text, 44, 6, INNER - 52, 50)
	return card
end

local function description(sheet: Frame, speciesId: string): TextLabel
	local card = AlienCards[speciesId]
	local content = card.Description
	if card.Highlight then
		local from, to = string.find(content, card.Highlight, 1, true)
		if from and to then
			content =
				`{string.sub(content, 1, from - 1)}<font color="{WORD}">{card.Highlight}</font>{string.sub(
					content,
					to + 1
				)}`
		end
	end
	local text = words(sheet, "Description", content, 16, Colors.Light)
	text.RichText = true
	placed(text, 12, 150, INNER - 4, 76)
	text.TextYAlignment = Enum.TextYAlignment.Center
	return text
end

local function divider(sheet: Frame): Frame
	local line = box(sheet, "Divider", 10, 230, INNER, 12)
	shape(line, INNER / 4 - 6, 6, INNER / 2 - 22, 2, FAINT, 0.2, 0)
	shape(line, INNER * 3 / 4 + 6, 6, INNER / 2 - 22, 2, FAINT, 0.2, 0)
	shape(line, INNER / 2, 6, 9, 9, FAINT, 0, 0, 45)
	return line
end

-- Uma etiqueta por estado (normal e mutações): colorida se já foi descoberto.
local function states(sheet: Frame, mask: number): Frame
	local names = { { Name = "Normal", Color = Colors.Light } }
	for _, mutation in Mutations.List do
		table.insert(names, { Name = mutation.DisplayName, Color = Color3.fromHex(mutation.Color) })
	end
	local holder = box(sheet, "States", 10, 246, INNER, 44)
	local grid = Instance.new("UIGridLayout")
	grid.CellPadding = UDim2.fromOffset(5, 5)
	grid.CellSize = UDim2.new(0.25, -4, 0, 19)
	grid.SortOrder = Enum.SortOrder.LayoutOrder
	grid.Parent = holder
	for index, state in names do
		local found = Catalog.Has(mask, index)
		local chip = box(holder, `State{index}`, 0, 0, 0, 0)
		chip.LayoutOrder = index
		plate(
			chip,
			if found then state.Color else SLOT,
			8,
			if found then Colors.Light else nil,
			Theme.Stroke.Thin
		)
		local text =
			words(chip, "Label", if found then state.Name else "?", 13, if found then Colors.Text else FAINT)
		text.Position = UDim2.fromOffset(3, 1)
		text.Size = UDim2.new(1, -6, 1, -2)
	end
	return holder
end

function AlienCard.Has(speciesId: string): boolean
	return AlienCards[speciesId] ~= nil
end

-- Monta a carta no meio de `parent`; quem a usa liga o botão de fechar. `mask` são os estados já
-- descobertos (Logic/Catalog).
function AlienCard.new(parent: GuiBase2d, speciesId: string, mask: number): Card
	local color = AlienCard.ColorOf(speciesId)

	local root = box(parent, "AlienCard", 0, 0, WIDTH, HEIGHT)
	root.AnchorPoint = Vector2.new(0.5, 0.5)
	root.Position = UDim2.fromScale(0.5, 0.5)
	plate(root, BACKGROUND, 16)
	root.Active = true

	local scale = Instance.new("UIScale")
	scale.Parent = root
	local function fit()
		local room = parent.AbsoluteSize
		if room.X > 0 and room.Y > 0 then
			scale.Scale = math.min((room.X - 12) / WIDTH, (room.Y - 12) / HEIGHT, MAX_SCALE)
		end
	end
	local watching = parent:GetPropertyChangedSignal("AbsoluteSize"):Connect(fit)
	root.Destroying:Connect(function()
		watching:Disconnect()
	end)
	fit()

	-- Segura os toques dentro da carta (o véu a fecharia).
	local catcher = Instance.new("TextButton")
	catcher.Name = "Catcher"
	catcher.AutoButtonColor = false
	catcher.Selectable = false
	catcher.Text = ""
	catcher.BackgroundTransparency = 1
	catcher.Size = UDim2.fromScale(1, 1)
	catcher.ZIndex = 0
	catcher.Parent = root

	backdrop(root, color)
	header(root, speciesId, color)
	local art = illustration(root, speciesId, color)

	local sheet = box(root, "Sheet", SHEET_X, SHEET_Y, SHEET_WIDTH, SHEET_HEIGHT)
	plate(sheet, SHEET, 16)
	paw(sheet, SHEET_WIDTH - 34, 28)
	local blocks: { GuiObject } = {
		rarityChip(sheet, speciesId),
		family(sheet, speciesId),
		tip(sheet, speciesId),
		description(sheet, speciesId),
		divider(sheet),
		states(sheet, mask),
	}

	local close = Kit.Button(root, "Close", Colors.Danger, UDim.new(0, 12))
	close.Root.AnchorPoint = Vector2.new(1, 0)
	close.Root.Position = UDim2.fromOffset(WIDTH - MARGIN, 8)
	close.Root.Size = UDim2.fromOffset(54, 54)
	local cross = Icons.new(close.Face, "Close", UDim2.fromOffset(30, 30))
	cross.AnchorPoint = Vector2.new(0.5, 0.5)
	cross.Position = UDim2.fromScale(0.5, 0.5)

	return { Panel = { Root = root, Close = close.Root }, Art = art, Blocks = blocks }
end

return AlienCard
