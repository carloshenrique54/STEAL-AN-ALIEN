--!strict
-- A carinha do BIP em 2D, para o balão que fala com o jogador: antena, tela com olhos e boca e
-- o nome embaixo. Quem usa decide o tamanho do quadro (um pouco mais alto que largo).

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config.Intro)
local Widgets = require(script.Parent.Widgets)

local Colors = Widgets.Colors
local ANTENNA = 8
local NAME = 14

local BipFace = {}

-- Quanto o quadro precisa ter a mais de altura que de largura.
BipFace.Extra = ANTENNA + NAME

local function block(parent: Instance, color: Color3, position: UDim2, size: UDim2, round: number): Frame
	local new = Instance.new("Frame")
	new.AnchorPoint = Vector2.new(0.5, 0)
	new.Position = position
	new.Size = size
	new.BackgroundColor3 = color
	new.BorderSizePixel = 0
	new.Parent = parent
	Widgets.Round(new, round)
	return new
end

function BipFace.new(parent: Instance): Frame
	local face = Instance.new("Frame")
	face.Name = "BipFace"
	face.BackgroundTransparency = 1
	face.Parent = parent

	block(face, Colors.Panel, UDim2.fromScale(0.5, 0), UDim2.fromOffset(3, ANTENNA), 1)
	block(face, Colors.Yellow, UDim2.fromScale(0.5, 0), UDim2.fromOffset(7, 7), 4)

	local screen =
		block(face, Colors.Panel, UDim2.new(0.5, 0, 0, ANTENNA), UDim2.new(1, 0, 1, -(ANTENNA + NAME)), 8)
	for _, x in { 0.32, 0.68 } do
		block(screen, Colors.Cyan, UDim2.fromScale(x, 0.22), UDim2.fromScale(0.16, 0.34), 3)
	end
	block(screen, Colors.Cyan, UDim2.fromScale(0.5, 0.68), UDim2.fromScale(0.42, 0.1), 2)

	local name = Widgets.Label(face, Config.Guide, 12, Colors.Panel)
	name.AnchorPoint = Vector2.new(0.5, 1)
	name.Position = UDim2.fromScale(0.5, 1)
	name.Size = UDim2.new(1, 0, 0, NAME)
	name.TextXAlignment = Enum.TextXAlignment.Center
	return face
end

return BipFace
