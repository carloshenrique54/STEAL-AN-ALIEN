--!strict
-- A logo do jogo (Config/Intro.Logo, imagem 2:1), na tela inicial e no fim da abertura. Sem o id
-- da imagem, o nome do jogo escrito numa placa da carta.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config.Intro)
local Kit = require(script.Parent.Kit)
local Plate = require(script.Parent.Plate)
local Theme = require(script.Parent.Theme)

local PLATE_TEXT = 56

local Logo = {}

-- Ocupa o quadro devolvido; posição e tamanho dele ficam com quem chama.
function Logo.new(parent: Instance): Frame
	local holder = Instance.new("Frame")
	holder.Name = "Logo"
	holder.BackgroundTransparency = 1

	if Config.Logo ~= "" then
		local image = Instance.new("ImageLabel")
		image.Name = "Image"
		image.BackgroundTransparency = 1
		image.Image = Config.Logo
		image.ScaleType = Enum.ScaleType.Fit
		image.Size = UDim2.fromScale(1, 1)
		image.Parent = holder
	else
		local plate = Instance.new("Frame")
		plate.Name = "Plate"
		plate.AnchorPoint = Vector2.new(0.5, 0.5)
		plate.Position = UDim2.fromScale(0.5, 0.5)
		plate.Size = UDim2.new(1, -8, 0.6, 0)
		Plate.Paint(plate, Plate.Background, 18, Theme.Colors.Warning)
		plate.Parent = holder
		local name = Plate.Words(plate, "Name", Config.Title, PLATE_TEXT, Theme.Colors.Light)
		name.Position = UDim2.fromOffset(12, 6)
		name.Size = UDim2.new(1, -24, 1, -12)
		Kit.Inked(name)
		name.TextColor3 = Theme.Colors.Warning
	end

	holder.Parent = parent
	return holder
end

return Logo
