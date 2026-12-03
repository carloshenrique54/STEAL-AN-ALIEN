--!strict
-- Desenho do Radar de Bolso: um celular no canto da tela, com varredura girando e um ponto por
-- sinal. No computador fica embaixo à direita, acima do quadro da isca; no toque, no alto, ao
-- lado da Gosma. Só desenha; quem acha os sinais é o DetectorController.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local DetectorConfig = require(ReplicatedStorage.Shared.Config.Detector)

local CYAN = Color3.fromRGB(0, 229, 255)
local BODY = Color3.fromRGB(46, 54, 78)
local SCREEN = Color3.fromRGB(8, 22, 28)
local PANEL = Color3.fromRGB(10, 40, 48)
local SIGNAL = Color3.fromRGB(150, 255, 90)
-- Raio útil, em fração do lado: os sinais não encostam na borda.
local REACH = 0.45
-- Rastro da varredura: atraso (radianos) e transparência de cada linha.
local TRAIL = { { 0, 0 }, { 0.18, 0.55 }, { 0.36, 0.8 } }
-- Moldura do celular, em pixels.
local SIDE = 6
local HEADER = 16
local FOOTER = 16
local MARGIN = 5
local SLIDE_IN = TweenInfo.new(0.35, Enum.EasingStyle.Back, Enum.EasingDirection.Out)
local SLIDE_OUT = TweenInfo.new(0.4, Enum.EasingStyle.Quad, Enum.EasingDirection.In)

export type Blip = { X: number, Y: number, Glow: number, Nearest: boolean }

export type Radar = {
	SetVisible: (visible: boolean) -> (),
	SetTouch: (touch: boolean) -> (),
	Draw: (blips: { Blip }, sweepAngle: number, caption: string) -> (),
}

local function round(parent: Instance, radius: UDim)
	local corner = Instance.new("UICorner")
	corner.CornerRadius = radius
	corner.Parent = parent
end

local function box(parent: Instance, color: Color3, radius: UDim): Frame
	local frame = Instance.new("Frame")
	frame.BackgroundColor3 = color
	frame.BorderSizePixel = 0
	round(frame, radius)
	frame.Parent = parent
	return frame
end

local function circle(parent: Instance, scale: number): Frame
	local frame = box(parent, PANEL, UDim.new(1, 0))
	frame.AnchorPoint = Vector2.new(0.5, 0.5)
	frame.Position = UDim2.fromScale(0.5, 0.5)
	frame.Size = UDim2.fromScale(scale, scale)
	frame.BackgroundTransparency = 1
	return frame
end

local function outline(parent: Instance, thickness: number, transparency: number)
	local stroke = Instance.new("UIStroke")
	stroke.Color = CYAN
	stroke.Thickness = thickness
	stroke.Transparency = transparency
	stroke.Parent = parent
end

local Radar = {}

function Radar.new(playerGui: Instance): Radar
	local gui = Instance.new("ScreenGui")
	gui.Name = "RadarHud"
	gui.ResetOnSpawn = false
	-- Atrás das janelas (loja, mutação, base cheia).
	gui.DisplayOrder = -1
	gui.Enabled = false
	gui.Parent = playerGui

	local phone = box(gui, BODY, UDim.new(0, 18))
	phone.Name = "Phone"
	outline(phone, 3, 0)

	local speaker = box(phone, SCREEN, UDim.new(1, 0))
	speaker.AnchorPoint = Vector2.new(0.5, 0.5)
	speaker.Position = UDim2.new(0.5, 0, 0, HEADER / 2)
	speaker.Size = UDim2.fromOffset(34, 5)

	local home = box(phone, CYAN, UDim.new(1, 0))
	home.AnchorPoint = Vector2.new(0.5, 0.5)
	home.Position = UDim2.new(0.5, 0, 1, -FOOTER / 2)
	home.Size = UDim2.fromOffset(9, 9)

	local screen = box(phone, SCREEN, UDim.new(0, 10))
	screen.Name = "Screen"
	screen.Position = UDim2.fromOffset(SIDE, HEADER)
	screen.Size = UDim2.new(1, -SIDE * 2, 1, -HEADER - FOOTER)

	local face = circle(screen, 1)
	face.AnchorPoint = Vector2.new(0.5, 0)
	face.BackgroundTransparency = 0
	outline(face, 2, 0)
	outline(circle(face, 0.62), 1, 0.7)
	outline(circle(face, 0.28), 1, 0.7)

	local sweep: { Frame } = {}
	for _, step in TRAIL do
		local line = box(face, CYAN, UDim.new(0, 0))
		line.AnchorPoint = Vector2.new(0.5, 0.5)
		line.Size = UDim2.new(0, 2, REACH, 0)
		line.BackgroundTransparency = step[2]
		table.insert(sweep, line)
	end

	local me = circle(face, 0.07)
	me.BackgroundColor3 = Color3.new(1, 1, 1)
	me.BackgroundTransparency = 0

	local caption = Instance.new("TextLabel")
	caption.Name = "Caption"
	caption.AnchorPoint = Vector2.new(0.5, 1)
	caption.Position = UDim2.new(0.5, 0, 1, -2)
	caption.BackgroundTransparency = 1
	caption.Font = Enum.Font.FredokaOne
	caption.TextColor3 = Color3.new(1, 1, 1)
	caption.Parent = screen

	local dots: { Frame } = {}

	local function newDot(): Frame
		local dot = circle(face, 0.1)
		dot.BackgroundColor3 = SIGNAL
		dot.ZIndex = 2
		table.insert(dots, dot)
		return dot
	end

	local rest = UDim2.new()
	-- Fora da tela, do lado em que o celular fica: embaixo no computador, em cima no toque.
	local away = UDim2.new()
	local shown = false
	local layout: boolean? = nil
	local tween: Tween? = nil

	local function setTouch(touch: boolean)
		if layout == touch then
			return
		end
		layout = touch
		local size = if touch then DetectorConfig.RadarTouchSize else DetectorConfig.RadarSize
		local captionHeight = if touch then 16 else 32
		local width = size + (MARGIN + SIDE) * 2
		local height = HEADER + MARGIN + size + captionHeight + 4 + FOOTER
		phone.Size = UDim2.fromOffset(width, height)
		phone.AnchorPoint = Vector2.new(1, if touch then 0 else 1)
		-- No toque, à esquerda do painel da Gosma (190 + margem); no PC, acima do quadro da isca.
		rest = if touch then UDim2.new(1, -216, 0, 8) else UDim2.new(1, -16, 1, -84)
		-- As folgas cobrem a distância até a borda (no alto, também a barra do Roblox).
		away = rest + UDim2.fromOffset(0, if touch then -(height + 80) else height + 100)
		if tween then
			tween:Cancel()
		end
		phone.Position = if shown then rest else away
		gui.Enabled = shown
		face.Position = UDim2.new(0.5, 0, 0, MARGIN)
		face.Size = UDim2.fromOffset(size, size)
		caption.Size = UDim2.new(1, 0, 0, captionHeight)
		caption.TextSize = if touch then 11 else 12
	end
	setTouch(false)

	return {
		-- Sobe ao ser tirado do bolso e desce ao ser guardado (no toque, o caminho inverso).
		SetVisible = function(visible: boolean)
			if visible == shown then
				return
			end
			shown = visible
			if tween then
				tween:Cancel()
			end
			local move = TweenService:Create(
				phone,
				if visible then SLIDE_IN else SLIDE_OUT,
				{ Position = if visible then rest else away }
			)
			move.Completed:Connect(function(state)
				if state == Enum.PlaybackState.Completed and not shown then
					gui.Enabled = false
				end
			end)
			tween = move
			gui.Enabled = true
			move:Play()
		end,
		SetTouch = setTouch,
		Draw = function(blips: { Blip }, sweepAngle: number, text: string)
			caption.Text = text
			for index, line in sweep do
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
				dot.BackgroundTransparency = 0.65 * (1 - blip.Glow)
				dot.Visible = true
			end
			for index = #blips + 1, #dots do
				dots[index].Visible = false
			end
		end,
	}
end

return Radar
