--!strict
-- Os cartazes de procurado do Colecionador: um por espécie da visita, lado a lado, com a figura e a
-- recompensa que o servidor mandou. Quem está na mochila leva o carimbo.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Rarities = require(ReplicatedStorage.Shared.Config.Rarities)
local Species = require(ReplicatedStorage.Shared.Config.Species)
local Format = require(ReplicatedStorage.Shared.Util.Format)
local Kit = require(script.Parent.Kit)
local Plate = require(script.Parent.Plate)
local Portrait = require(script.Parent.Portrait)
local Theme = require(script.Parent.Theme)

local PAPER = Color3.fromRGB(235, 213, 162)
local PHOTO = Color3.fromRGB(250, 236, 200)
local INK = Color3.fromRGB(74, 42, 22)
local BANNER = Color3.fromRGB(122, 46, 30)
local GOLD = Color3.fromRGB(255, 215, 106)
local PIN = Color3.fromRGB(214, 64, 52)

local HEIGHT = 224
local GAP = 8
local PHOTO_SIZE = 82

export type Wanted = {
	Species: string,
	Reward: number,
	-- Há um na mochila.
	Carried: boolean,
}

local WantedPoster = {}

local function words(parent: Instance, name: string, content: string, y: number, size: number, tint: Color3)
	local label = Plate.Words(parent, name, content, size, tint)
	label.Position = UDim2.fromOffset(4, y)
	label.Size = UDim2.new(1, -8, 0, size + 4)
	return label
end

local function poster(row: Frame, index: number, count: number, wanted: Wanted)
	local species = Species.ById[wanted.Species]
	local rarity = Rarities.ById[species.Rarity]

	local sheet = Instance.new("Frame")
	sheet.Name = `Poster{species.Id}`
	sheet.LayoutOrder = index
	sheet.Size = UDim2.new(1 / count, -math.ceil(GAP * (count - 1) / count), 1, 0)
	Plate.Paint(sheet, PAPER, 6, INK, Theme.Stroke.Thick)
	sheet.Parent = row

	Plate.Shape(sheet, 0, 0, 12, 12, PIN, 0, 0.5).Position = UDim2.new(0.5, 0, 0, 7)
	words(sheet, "Head", "PROCURADO", 14, Theme.TextSize.Title, INK)

	local photo = Instance.new("Frame")
	photo.Name = "Photo"
	photo.AnchorPoint = Vector2.new(0.5, 0)
	photo.Position = UDim2.new(0.5, 0, 0, 42)
	photo.Size = UDim2.fromOffset(PHOTO_SIZE, PHOTO_SIZE)
	Plate.Paint(photo, PHOTO, 4, Color3.fromHex(rarity.Color), Theme.Stroke.Thick)
	photo.Parent = sheet
	Portrait.new(photo, species.Id, false)

	words(sheet, "Name", species.DisplayName, 128, Theme.TextSize.Body, INK)
	words(sheet, "Rarity", rarity.DisplayName, 148, Theme.TextSize.Tiny, INK:Lerp(PAPER, 0.25))

	local banner = Instance.new("Frame")
	banner.Name = "Reward"
	banner.Position = UDim2.new(0, 6, 1, -54)
	banner.Size = UDim2.new(1, -12, 0, 48)
	banner.BackgroundColor3 = BANNER
	banner.BorderSizePixel = 0
	Kit.Corner(banner, Theme.Radius.Small)
	banner.Parent = sheet
	words(banner, "Caption", "RECOMPENSA", 3, Theme.TextSize.Tiny, PHOTO)
	words(banner, "Value", `{Format.Number(wanted.Reward)} Gosma`, 21, Theme.TextSize.Body, GOLD)

	if wanted.Carried then
		local stamp = Instance.new("Frame")
		stamp.Name = "Stamp"
		stamp.AnchorPoint = Vector2.new(0.5, 0.5)
		stamp.Position = UDim2.new(0.5, 0, 0, 108)
		stamp.Size = UDim2.new(1, -10, 0, 24)
		stamp.Rotation = -8
		Plate.Paint(stamp, Theme.Colors.Positive, 4)
		stamp.ZIndex = 3
		stamp.Parent = sheet
		local label = Plate.Words(stamp, "Text", "NA MOCHILA!", Theme.TextSize.Small, Theme.Colors.Light)
		label.Size = UDim2.fromScale(1, 1)
		label.ZIndex = 4
		Kit.Inked(label)
	end
end

-- A fileira de cartazes, como um cartão da lista.
function WantedPoster.Row(list: Instance, order: number, posters: { Wanted })
	local row = Instance.new("Frame")
	row.Name = "Wanted"
	row.LayoutOrder = order
	row.BackgroundTransparency = 1
	row.Size = UDim2.new(1, 0, 0, HEIGHT)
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
