--!strict
-- Medidores de fôlego no desenho da carta: no teclado, uma plaquinha com gomos; no toque, um anel
-- de gomos em volta do botão de correr. Quem usa manda o valor (0 a 1) e se zerou.

local Plate = require(script.Parent.Plate)
local Icons = require(script.Parent.Icons)
local Kit = require(script.Parent.Kit)
local Theme = require(script.Parent.Theme)

local Colors = Theme.Colors

local SEGMENTS = 12
local DOTS = 14
local WIDTH = 236
local HEIGHT = 38
local ICON = 24

export type Meter = { Root: Frame, Draw: (value: number, tired: boolean) -> () }

local StaminaMeter = {}

local function shade(value: number, tired: boolean): Color3
	if tired then
		return Colors.Danger
	end
	return if value > 0.35 then Colors.Positive else Colors.Warning
end

-- Acende os gomos até `value`; o da ponta aceso pela metade fica mais fraco.
local function light(pieces: { Frame }, value: number, tired: boolean)
	local color = shade(value, tired)
	for index, piece in pieces do
		local fill = math.clamp(value * #pieces - (index - 1), 0, 1)
		piece.BackgroundColor3 = Plate.Slot:Lerp(color, fill)
	end
end

local function segment(parent: Instance, name: string): Frame
	local frame = Instance.new("Frame")
	frame.Name = name
	frame.BorderSizePixel = 0
	frame.BackgroundColor3 = Plate.Slot
	Kit.Corner(frame, UDim.new(0.4, 0))
	frame.Parent = parent
	return frame
end

function StaminaMeter.Bar(parent: Instance): Meter
	local root = Instance.new("Frame")
	root.Name = "Stamina"
	root.AnchorPoint = Vector2.new(0.5, 1)
	root.Size = UDim2.fromOffset(WIDTH, HEIGHT)
	local edge = Plate.Paint(root, Plate.Background, 19)

	local icon = Icons.new(root, "Skip", UDim2.fromOffset(ICON, ICON))
	icon.Position = UDim2.fromOffset(10, (HEIGHT - ICON) / 2)

	local pieces: { Frame } = {}
	local left = 10 + ICON + 8
	local step = (WIDTH - left - 14) / SEGMENTS
	for index = 1, SEGMENTS do
		local piece = segment(root, `Segment{index}`)
		piece.Position = UDim2.fromOffset(left + (index - 1) * step, 10)
		piece.Size = UDim2.fromOffset(step - 3, HEIGHT - 20)
		piece.Rotation = 12
		pieces[index] = piece
	end
	root.Parent = parent

	return {
		Root = root,
		Draw = function(value: number, tired: boolean)
			light(pieces, value, tired)
			edge.Color = if tired then Colors.Danger else Colors.Line
		end,
	}
end

function StaminaMeter.Ring(parent: Instance): Meter
	local root = Instance.new("Frame")
	root.Name = "StaminaRing"
	root.BackgroundTransparency = 1
	root.Size = UDim2.fromScale(1, 1)

	local pieces: { Frame } = {}
	for index = 1, DOTS do
		-- Do alto, no sentido do relógio.
		local angle = (index - 0.5) / DOTS * 2 * math.pi
		local piece = segment(root, `Dot{index}`)
		piece.AnchorPoint = Vector2.new(0.5, 0.5)
		piece.Position = UDim2.fromScale(0.5 + 0.4 * math.sin(angle), 0.5 - 0.4 * math.cos(angle))
		piece.Size = UDim2.fromScale(0.13, 0.085)
		piece.Rotation = math.deg(angle)
		piece.ZIndex = 5
		pieces[index] = piece
	end
	root.Parent = parent

	return {
		Root = root,
		Draw = function(value: number, tired: boolean)
			light(pieces, value, tired)
		end,
	}
end

return StaminaMeter
