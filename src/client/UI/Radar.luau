--!strict
-- Desenho do Radar de Bolso, com varredura girando e um ponto por sinal. No computador é um
-- celular embaixo à direita, acima do quadro da isca; no toque, um mostrador redondo no alto à
-- esquerda, que se guarda tocando nele e volta pelo botão pequeno deixado no lugar. Só desenha;
-- quem acha os sinais é o DetectorController.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local DetectorConfig = require(ReplicatedStorage.Shared.Config.Detector)
local TouchLayout = require(ReplicatedStorage.Shared.Logic.TouchLayout)
local Accessibility = require(script.Parent.Parent.State.Accessibility)
local Icons = require(script.Parent.Icons)
local Kit = require(script.Parent.Kit)
local Theme = require(script.Parent.Theme)

local Colors = Theme.Colors
local SCREEN = Color3.fromRGB(8, 22, 28)
-- Raio útil, em fração do lado: os sinais não encostam na borda.
local REACH = 0.45
-- Rastro da varredura: atraso (radianos) e transparência de cada linha.
local TRAIL = { { 0, 0 }, { 0.18, 0.55 }, { 0.36, 0.8 } }
-- Moldura do celular (computador), em pixels.
local SIDE = 6
local HEADER = 16
local FOOTER = 16
local MARGIN = 5
local CAPTION_HEIGHT = 32
-- Mostrador do toque: aro em volta da tela e o lugar dele, abaixo da linha dos menus.
local RIM = 4
local DISC_AT = UDim2.fromOffset(19, TouchLayout.RadarTop)
local STOWED_SIZE = 56
local SLIDE_IN = TweenInfo.new(0.35, Enum.EasingStyle.Back, Enum.EasingDirection.Out)
local SLIDE_OUT = TweenInfo.new(0.4, Enum.EasingStyle.Quad, Enum.EasingDirection.In)

export type Blip = { X: number, Y: number, Glow: number, Nearest: boolean }

export type Radar = {
	SetVisible: (visible: boolean) -> (),
	-- No toque, o botão pequeno que traz o radar de volta.
	SetStowed: (stowed: boolean) -> (),
	SetTouch: (touch: boolean) -> (),
	Draw: (blips: { Blip }, sweepAngle: number, caption: string) -> (),
}

local function box(parent: Instance, color: Color3, radius: UDim): Frame
	local frame = Instance.new("Frame")
	frame.BackgroundColor3 = color
	frame.BorderSizePixel = 0
	Kit.Corner(frame, radius)
	frame.Parent = parent
	return frame
end

local function circle(parent: Instance, scale: number): Frame
	local frame = box(parent, SCREEN, Theme.Radius.Round)
	frame.AnchorPoint = Vector2.new(0.5, 0.5)
	frame.Position = UDim2.fromScale(0.5, 0.5)
	frame.Size = UDim2.fromScale(scale, scale)
	frame.BackgroundTransparency = 1
	return frame
end

local function ring(parent: Instance, thickness: number, transparency: number)
	local stroke = Instance.new("UIStroke")
	stroke.Color = Colors.Accent
	stroke.Thickness = thickness
	stroke.Transparency = transparency
	stroke.Parent = parent
end

local Radar = {}

function Radar.new(playerGui: Instance, onTap: () -> ()): Radar
	local gui = Instance.new("ScreenGui")
	gui.Name = "RadarHud"
	gui.ResetOnSpawn = false
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	-- Atrás das janelas (loja, mutação, base cheia).
	gui.DisplayOrder = -1
	gui.Parent = playerGui

	-- Computador: o celular inteiro.
	local radarSize = DetectorConfig.RadarSize
	local phone = Kit.Panel(gui, "Phone", Colors.SurfaceRaised, Theme.Radius.Large)
	phone.AnchorPoint = Vector2.new(1, 1)
	phone.Size = UDim2.fromOffset(
		radarSize + (MARGIN + SIDE) * 2,
		HEADER + MARGIN + radarSize + CAPTION_HEIGHT + 4 + FOOTER
	)
	phone.Visible = false

	local speaker = box(phone, Colors.Line, Theme.Radius.Round)
	speaker.AnchorPoint = Vector2.new(0.5, 0.5)
	speaker.Position = UDim2.new(0.5, 0, 0, HEADER / 2)
	speaker.Size = UDim2.fromOffset(34, 5)

	local home = box(phone, Colors.Line, Theme.Radius.Round)
	home.AnchorPoint = Vector2.new(0.5, 0.5)
	home.Position = UDim2.new(0.5, 0, 1, -FOOTER / 2)
	home.Size = UDim2.fromOffset(9, 9)

	local screen = box(phone, SCREEN, Theme.Radius.Small)
	screen.Name = "Screen"
	screen.Position = UDim2.fromOffset(SIDE, HEADER)
	screen.Size = UDim2.new(1, -SIDE * 2, 1, -HEADER - FOOTER)

	-- Toque: o mostrador redondo, com a distância numa etiqueta embaixo.
	local touchSize = DetectorConfig.RadarTouchSize
	local disc = Kit.Panel(gui, "Disc", Colors.SurfaceRaised, Theme.Radius.Round)
	disc.Size = UDim2.fromOffset(touchSize + RIM * 2, touchSize + RIM * 2)
	disc.Visible = false

	local chip = Kit.Panel(disc, "Chip", Colors.Surface, Theme.Radius.Round)
	chip.AnchorPoint = Vector2.new(0.5, 0.5)
	chip.Position = UDim2.new(0.5, 0, 1, -2)
	chip.Size = UDim2.fromOffset(72, 20)
	chip.ZIndex = 3

	local tap = Instance.new("TextButton")
	tap.Name = "Tap"
	tap.BackgroundTransparency = 1
	tap.Text = ""
	tap.Size = UDim2.fromScale(1, 1)
	tap.ZIndex = 4
	tap.Parent = disc
	tap.Activated:Connect(onTap)

	local stowedButton = Kit.Button(gui, "RadarStowed", Colors.SurfaceRaised, Theme.Radius.Large)
	stowedButton.Root.Position = DISC_AT
	stowedButton.Root.Size = UDim2.fromOffset(STOWED_SIZE, STOWED_SIZE)
	stowedButton.Root.Visible = false
	local stowedIcon = Icons.new(stowedButton.Face, "Radar", UDim2.fromOffset(34, 34))
	stowedIcon.AnchorPoint = Vector2.new(0.5, 0.5)
	stowedIcon.Position = UDim2.fromScale(0.5, 0.5)
	stowedButton.Root.Activated:Connect(onTap)

	-- O mostrador em si é um só e muda de casa conforme o jeito de jogar.
	local face = box(screen, SCREEN, Theme.Radius.Round)
	face.Name = "Face"
	ring(face, 2, 0)
	ring(circle(face, 0.62), 1, 0.7)
	ring(circle(face, 0.28), 1, 0.7)

	local sweep: { Frame } = {}
	for _, step in TRAIL do
		local line = box(face, Colors.Accent, UDim.new(0, 0))
		line.AnchorPoint = Vector2.new(0.5, 0.5)
		line.Size = UDim2.new(0, 2, REACH, 0)
		line.BackgroundTransparency = step[2]
		table.insert(sweep, line)
	end

	local me = circle(face, 0.07)
	me.BackgroundColor3 = Colors.Light
	me.BackgroundTransparency = 0

	local caption = Kit.Label(screen, "Caption", "", Theme.TextSize.Tiny, Colors.Light)

	local dots: { Frame } = {}

	local function newDot(): Frame
		local dot = circle(face, 0.1)
		dot.BackgroundColor3 = Colors.Positive
		dot.ZIndex = 2
		table.insert(dots, dot)
		return dot
	end

	local body = phone
	local rest = UDim2.new()
	-- Fora da tela, do lado em que o radar fica: embaixo no computador, à esquerda no toque.
	local away = UDim2.new()
	local shown = false
	local stowed = false
	local layout: boolean? = nil
	local tween: Tween? = nil

	local function setTouch(touch: boolean)
		if layout == touch then
			return
		end
		layout = touch
		if tween then
			tween:Cancel()
		end
		body.Visible = false
		body = if touch then disc else phone
		rest = if touch then DISC_AT else UDim2.new(1, -19, 1, -84)
		away = rest
			+ if touch
				then UDim2.fromOffset(-(touchSize + 120), 0)
				else UDim2.fromOffset(0, phone.Size.Y.Offset + 100)
		body.Position = if shown then rest else away
		body.Visible = shown

		face.Parent = if touch then disc else screen
		face.AnchorPoint = Vector2.new(0.5, 0)
		face.Position = UDim2.new(0.5, 0, 0, if touch then RIM else MARGIN)
		local size = if touch then touchSize else radarSize
		face.Size = UDim2.fromOffset(size, size)

		caption.Parent = if touch then chip else screen
		caption.AnchorPoint = Vector2.new(0.5, 1)
		caption.Position = if touch then UDim2.fromScale(0.5, 1) else UDim2.new(0.5, 0, 1, -2)
		caption.Size = if touch then UDim2.fromScale(1, 1) else UDim2.new(1, 0, 0, CAPTION_HEIGHT)
		caption.TextColor3 = if touch then Colors.Text else Colors.Light
		caption.ZIndex = 3
		stowedButton.Root.Visible = touch and stowed
	end
	setTouch(false)

	return {
		-- Sai do bolso deslizando e volta do mesmo jeito.
		SetVisible = function(visible: boolean)
			if visible == shown then
				return
			end
			shown = visible
			if tween then
				tween:Cancel()
			end
			local moving = body
			if Accessibility.ReducedMotion() then
				moving.Position = rest
				moving.Visible = visible
				tween = nil
				return
			end
			local move = TweenService:Create(
				moving,
				if visible then SLIDE_IN else SLIDE_OUT,
				{ Position = if visible then rest else away }
			)
			move.Completed:Connect(function(state)
				if state == Enum.PlaybackState.Completed and not shown then
					moving.Visible = false
				end
			end)
			tween = move
			moving.Visible = true
			move:Play()
		end,
		SetStowed = function(value: boolean)
			stowed = value
			stowedButton.Root.Visible = layout == true and value
		end,
		SetTouch = setTouch,
		Draw = function(blips: { Blip }, sweepAngle: number, text: string)
			caption.Text = text
			-- Com menos movimento não há varredura: os pontos ficam acesos.
			local still = Accessibility.ReducedMotion()
			for index, line in sweep do
				line.Visible = not still
				local angle = sweepAngle - TRAIL[index][1]
				line.Position =
					UDim2.fromScale(0.5 + math.sin(angle) * REACH / 2, 0.5 - math.cos(angle) * REACH / 2)
				line.Rotation = math.deg(angle)
			end
			for index, blip in blips do
				local dot: Frame = dots[index] or newDot()
				local size = if blip.Nearest then 0.14 else 0.09
				dot.Size = UDim2.fromScale(size, size)
				dot.Position = UDim2.fromScale(0.5 + blip.X * REACH, 0.5 - blip.Y * REACH)
				dot.BackgroundTransparency = if still then 0 else 0.65 * (1 - blip.Glow)
				dot.Visible = true
			end
			for index = #blips + 1, #dots do
				dots[index].Visible = false
			end
		end,
	}
end

return Radar
