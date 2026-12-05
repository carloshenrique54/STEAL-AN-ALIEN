--!strict
-- Medidores de fôlego no desenho da carta: no teclado, uma plaquinha com gomos; no toque, um anel
-- de gomos em volta do botão de correr. Quem usa manda o valor (0 a 1) e se zerou.

local TweenService = game:GetService("TweenService")

local Accessibility = require(script.Parent.Parent.State.Accessibility)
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
-- Folga em volta da barra para o traço e o pulo da entrada não serem cortados.
local PAD = 8
-- Entrada e saída: de quanto abaixo ela vem e quanto demora.
local DROP = 26
local ENTER = TweenInfo.new(0.32, Enum.EasingStyle.Back, Enum.EasingDirection.Out)
local LEAVE = TweenInfo.new(0.22, Enum.EasingStyle.Quad, Enum.EasingDirection.In)

export type Meter = { Root: GuiObject, Draw: (value: number, tired: boolean) -> () }

export type Bar = {
	Draw: (value: number, tired: boolean) -> (),
	-- Põe a base da barra neste ponto da tela.
	Place: (position: UDim2) -> (),
	-- Entra pulando de baixo, ou desce sumindo.
	Show: (shown: boolean) -> (),
}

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

function StaminaMeter.Bar(parent: Instance): Bar
	-- O grupo permite sumir com a barra inteira de uma vez.
	local group = Instance.new("CanvasGroup")
	group.Name = "Stamina"
	group.BackgroundTransparency = 1
	group.AnchorPoint = Vector2.new(0.5, 1)
	group.Size = UDim2.fromOffset(WIDTH + PAD * 2, HEIGHT + PAD * 2)
	group.GroupTransparency = 1
	group.Visible = false

	local root = Instance.new("Frame")
	root.Name = "Plate"
	root.AnchorPoint = Vector2.new(0.5, 0.5)
	root.Position = UDim2.fromScale(0.5, 0.5)
	root.Size = UDim2.fromOffset(WIDTH, HEIGHT)
	local edge = Plate.Paint(root, Plate.Background, 19)
	local scale = Instance.new("UIScale")
	scale.Parent = root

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
	root.Parent = group
	group.Parent = parent

	local base = UDim2.fromScale(0.5, 1)
	local shown = false
	local tweens: { Tween } = {}

	local function below(): UDim2
		return base + UDim2.fromOffset(0, PAD + DROP)
	end

	local function settled(): UDim2
		return base + UDim2.fromOffset(0, PAD)
	end

	local function show(value: boolean)
		if value == shown then
			return
		end
		shown = value
		for _, tween in tweens do
			tween:Cancel()
		end
		table.clear(tweens)
		if Accessibility.ReducedMotion() then
			group.Position = settled()
			group.GroupTransparency = 0
			scale.Scale = 1
			group.Visible = value
			return
		end
		if value and not group.Visible then
			group.Position = below()
			group.GroupTransparency = 1
			scale.Scale = 0.7
			group.Visible = true
		end
		local info = if value then ENTER else LEAVE
		local move = TweenService:Create(group, info, { Position = if value then settled() else below() })
		local fade = TweenService:Create(group, LEAVE, { GroupTransparency = if value then 0 else 1 })
		local grow = TweenService:Create(scale, info, { Scale = if value then 1 else 0.7 })
		tweens = { move, fade, grow }
		move.Completed:Connect(function(state)
			if state == Enum.PlaybackState.Completed and not shown then
				group.Visible = false
			end
		end)
		for _, tween in tweens do
			tween:Play()
		end
	end

	return {
		Draw = function(value: number, tired: boolean)
			light(pieces, value, tired)
			edge.Color = if tired then Colors.Danger else Colors.Line
		end,
		Place = function(position: UDim2)
			base = position
			group.Position = settled()
		end,
		Show = show,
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
