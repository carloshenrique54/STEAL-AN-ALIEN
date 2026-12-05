--!strict
-- Os cartazes de procurado do Colecionador: um por espécie da visita, lado a lado, de papel velho
-- rasgado nas beiradas, pregado ou colado com fita, com a figura e a recompensa que o servidor
-- mandou. Quem está na mochila leva o carimbo. Tudo feito de quadros, sem imagem.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Rarities = require(ReplicatedStorage.Shared.Config.Rarities)
local Species = require(ReplicatedStorage.Shared.Config.Species)
local Format = require(ReplicatedStorage.Shared.Util.Format)
local Kit = require(script.Parent.Kit)
local Plate = require(script.Parent.Plate)
local Portrait = require(script.Parent.Portrait)
local Theme = require(script.Parent.Theme)

local PAPERS = {
	Color3.fromRGB(232, 208, 154),
	Color3.fromRGB(222, 196, 142),
	Color3.fromRGB(238, 217, 168),
}
local PHOTO = Color3.fromRGB(250, 236, 200)
local INK = Color3.fromRGB(74, 42, 22)
local BURNT = Color3.fromRGB(146, 100, 56)
local RED = Color3.fromRGB(150, 44, 30)
local PIN = Color3.fromRGB(214, 64, 52)
local TAPE = Color3.fromRGB(255, 250, 226)
local FONT = Enum.Font.Bangers

local HEIGHT = 248
local GAP = 12
local PHOTO_SIZE = 82
-- Quanto o rasgo avança para fora do corpo do cartaz, em cima e embaixo.
local EDGE = 10
local TEETH = 13
-- Lado do dente, altura e quanto cada um sobra: repetido ao longo da beirada.
local BITES = { 13, 8, 15, 10, 6, 14, 9, 12, 7, 15, 11, 8, 13 }

export type Wanted = {
	Species: string,
	Reward: number,
	-- Há um na mochila.
	Carried: boolean,
}

local WantedPoster = {}

local function frame(parent: Instance, name: string, color: Color3, layer: number): Frame
	local made = Instance.new("Frame")
	made.Name = name
	made.BackgroundColor3 = color
	made.BorderSizePixel = 0
	made.ZIndex = layer
	made.Parent = parent
	return made
end

-- Quadrado virado de ponta: dente de papel ou mordida de rasgo.
local function diamond(
	parent: Instance,
	position: UDim2,
	side: number,
	turn: number,
	color: Color3,
	layer: number
): Frame
	local made = frame(parent, "Tear", color, layer)
	made.AnchorPoint = Vector2.new(0.5, 0.5)
	made.Position = position
	made.Size = UDim2.fromOffset(side, side)
	made.Rotation = turn
	return made
end

local function strip(
	parent: Instance,
	position: UDim2,
	size: UDim2,
	turn: number,
	color: Color3,
	alpha: number,
	layer: number
): Frame
	local made = frame(parent, "Strip", color, layer)
	made.AnchorPoint = Vector2.new(0.5, 0.5)
	made.Position = position
	made.Size = size
	made.Rotation = turn
	made.BackgroundTransparency = alpha
	return made
end

-- O papel: o corpo, os dentes das beiradas (com a borda queimada atrás), as mordidas dos lados, os
-- riscos e as manchas. `seed` muda o desenho de um cartaz para o outro.
local function paper(sheet: Frame, seed: number, color: Color3)
	local body = frame(sheet, "Body", color, 3)
	body.Position = UDim2.fromOffset(0, EDGE)
	body.Size = UDim2.new(1, 0, 1, -EDGE * 2)
	local rim = frame(sheet, "Rim", BURNT, 1)
	rim.Position = UDim2.fromOffset(-2, EDGE)
	rim.Size = UDim2.new(1, 4, 1, -EDGE * 2)

	for index = 1, TEETH do
		local x = (index - 0.5) / TEETH
		for edge, base in { EDGE, -EDGE } do
			local bite = BITES[(index * edge + seed * 3) % #BITES + 1]
			local depth = (bite % 5) - 2
			local y = if edge == 1 then UDim.new(0, base + depth) else UDim.new(1, base - depth)
			local at = UDim2.new(UDim.new(x, 0), y)
			local turn = 45 + (bite % 7) * 3 - 9
			diamond(sheet, at, bite, turn, color, 3)
			diamond(sheet, at, bite + 4, turn, BURNT, 1)
		end
	end

	-- Mordidas nos lados, na cor da janela, com um vinco saindo de cada uma.
	local bites = {
		{ Left = true, Y = 0.22 + 0.17 * (seed % 3), Side = 13 },
		{ Left = false, Y = 0.68 - 0.19 * (seed % 3), Side = 17 },
	}
	for _, spec in bites do
		local x = if spec.Left then 0 else 1
		local inward = if spec.Left then 1 else -1
		local at = UDim2.fromScale(x, spec.Y)
		diamond(sheet, at, spec.Side + 4, 45, BURNT, 4)
		diamond(sheet, at - UDim2.fromOffset(3 * inward, 0), spec.Side + 2, 45, Plate.Background, 5)
		strip(
			sheet,
			UDim2.new(x, 17 * inward, spec.Y, 3),
			UDim2.fromOffset(16, 1),
			14 * inward,
			BURNT,
			0.2,
			4
		)
	end
	-- Canto arrancado.
	local corner = if seed % 2 == 0 then 1 else 0
	diamond(sheet, UDim2.new(corner, 0, 1, -EDGE), 26, 45, Plate.Background, 5)

	-- Vinco da dobra e manchas.
	strip(sheet, UDim2.fromScale(0.5, 0.56), UDim2.new(1, -14, 0, 1), -1.5 + seed % 3, BURNT, 0.55, 4)
	for index, spot in { { 0.18, 0.33, 22 }, { 0.84, 0.6, 14 }, { 0.7, 0.14, 9 } } do
		local size = spot[3] + (seed + index) % 4 * 2
		local stain = strip(
			sheet,
			UDim2.fromScale(if seed % 2 == 0 then spot[1] else 1 - spot[1], spot[2]),
			UDim2.fromOffset(size, size),
			0,
			BURNT,
			0.78,
			4
		)
		Kit.Corner(stain, UDim.new(0.5, 0))
	end
end

-- Preso na parede: um percevejo ou dois pedaços de fita.
local function fasten(sheet: Frame, seed: number)
	if seed % 2 == 0 then
		local head = strip(sheet, UDim2.new(0.5, 0, 0, EDGE + 3), UDim2.fromOffset(13, 13), 0, PIN, 0, 8)
		Kit.Corner(head, UDim.new(0.5, 0))
		local shine = strip(head, UDim2.fromScale(0.36, 0.34), UDim2.fromOffset(4, 4), 0, TAPE, 0.2, 9)
		Kit.Corner(shine, UDim.new(0.5, 0))
		return
	end
	for _, side in { 0, 1 } do
		strip(
			sheet,
			UDim2.new(side, if side == 0 then 9 else -9, 0, EDGE + 4),
			UDim2.fromOffset(34, 13),
			if side == 0 then -38 else 38,
			TAPE,
			0.45,
			8
		)
	end
end

local function words(
	parent: Instance,
	name: string,
	content: string,
	y: number,
	size: number,
	tint: Color3,
	font: Enum.Font?
): TextLabel
	local label = Plate.Words(parent, name, content, size, tint)
	label.Position = UDim2.fromOffset(6, y)
	label.Size = UDim2.new(1, -12, 0, size + 4)
	label.ZIndex = 6
	if font then
		label.Font = font
	end
	return label
end

local function poster(row: Frame, index: number, count: number, wanted: Wanted)
	local species = Species.ById[wanted.Species]
	local rarity = Rarities.ById[species.Rarity]

	local slot = frame(row, `Poster{species.Id}`, INK, 1)
	slot.BackgroundTransparency = 1
	slot.LayoutOrder = index
	slot.Size = UDim2.new(1 / count, -math.ceil(GAP * (count - 1) / count), 1, 0)
	-- Cada um pregado numa altura, como numa parede.
	local sheet = frame(slot, "Sheet", INK, 1)
	sheet.BackgroundTransparency = 1
	sheet.Position = UDim2.fromOffset(0, (index % 2) * 6)
	sheet.Size = UDim2.new(1, 0, 1, -8)

	paper(sheet, index, PAPERS[(index - 1) % #PAPERS + 1])
	fasten(sheet, index)

	words(sheet, "Head", "PROCURADO", 18, 26, INK, FONT)
	strip(sheet, UDim2.new(0.5, 0, 0, 49), UDim2.new(1, -22, 0, 2), 0, INK, 0, 6)
	strip(sheet, UDim2.new(0.5, 0, 0, 53), UDim2.new(1, -34, 0, 1), 0, INK, 0, 6)

	local photo = frame(sheet, "Photo", PHOTO, 6)
	photo.AnchorPoint = Vector2.new(0.5, 0)
	photo.Position = UDim2.new(0.5, 0, 0, 60)
	photo.Size = UDim2.fromOffset(PHOTO_SIZE, PHOTO_SIZE)
	local edge = Instance.new("UIStroke")
	edge.Color = INK
	edge.Thickness = Theme.Stroke.Thick
	edge.Parent = photo
	Portrait.new(photo, species.Id, false).ZIndex = 6
	-- Cantoneiras na cor da raridade.
	for _, x in { 0, 1 } do
		for _, y in { 0, 1 } do
			diamond(photo, UDim2.fromScale(x, y), 10, 45, Color3.fromHex(rarity.Color), 7)
		end
	end

	words(sheet, "Name", species.DisplayName, 145, 19, INK, FONT)
	words(sheet, "Rarity", rarity.DisplayName, 164, Theme.TextSize.Tiny, INK:Lerp(BURNT, 0.5))
	strip(sheet, UDim2.new(0.5, 0, 0, 182), UDim2.new(1, -22, 0, 1), 0, INK, 0, 6)
	words(sheet, "Caption", "RECOMPENSA", 183, Theme.TextSize.Tiny, INK)
	words(sheet, "Value", `{Format.Number(wanted.Reward)} GOSMA`, 197, 24, RED, FONT)

	if wanted.Carried then
		-- Carimbo de tinta: só o contorno e as letras, torto sobre a foto.
		local stamp = frame(sheet, "Stamp", PHOTO, 8)
		stamp.AnchorPoint = Vector2.new(0.5, 0.5)
		stamp.Position = UDim2.new(0.5, 0, 0, 128)
		stamp.Size = UDim2.new(1, -16, 0, 28)
		stamp.Rotation = -11
		stamp.BackgroundTransparency = 0.15
		local border = Instance.new("UIStroke")
		border.Color = RED
		border.Thickness = Theme.Stroke.Thick
		border.Parent = stamp
		local label = Plate.Words(stamp, "Text", "NA MOCHILA!", 20, RED)
		label.Font = FONT
		label.Size = UDim2.fromScale(1, 1)
		label.ZIndex = 9
	end
end

-- A fileira de cartazes, como um cartão da lista.
function WantedPoster.Row(list: Instance, order: number, posters: { Wanted })
	local row = Instance.new("Frame")
	row.Name = "Wanted"
	row.LayoutOrder = order
	row.BackgroundTransparency = 1
	row.Size = UDim2.new(1, 0, 0, HEIGHT)
	local padding = Instance.new("UIPadding")
	padding.PaddingLeft = UDim.new(0, 6)
	padding.PaddingRight = UDim.new(0, 6)
	padding.Parent = row
	local layout = Instance.new("UIListLayout")
	layout.FillDirection = Enum.FillDirection.Horizontal
	layout.HorizontalAlignment = Enum.HorizontalAlignment.Center
	layout.SortOrder = Enum.SortOrder.LayoutOrder
	layout.Padding = UDim.new(0, GAP)
	layout.Parent = row
	row.Parent = list
	for index, wanted in posters do
		poster(row, index, #posters, wanted)
	end
end

return WantedPoster
