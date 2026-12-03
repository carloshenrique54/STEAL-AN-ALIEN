--!strict
-- Desenho do radar do Detector: círculo no alto da tela, varredura girando e um ponto por sinal.
-- Só desenha; quem acha os sinais é o DetectorController.

local CYAN = Color3.fromRGB(0, 229, 255)
local PANEL = Color3.fromRGB(10, 28, 34)
local SIGNAL = Color3.fromRGB(150, 255, 90)
-- Raio útil, em fração do lado: os sinais não encostam na borda.
local REACH = 0.45
-- Rastro da varredura: atraso (radianos) e transparência de cada linha.
local TRAIL = { { 0, 0 }, { 0.18, 0.55 }, { 0.36, 0.8 } }

export type Blip = { X: number, Y: number, Glow: number, Nearest: boolean }

export type Radar = {
	SetVisible: (visible: boolean) -> (),
	SetSize: (pixels: number) -> (),
	Draw: (blips: { Blip }, sweepAngle: number, caption: string) -> (),
}

local function circle(parent: Instance, scale: number): Frame
	local frame = Instance.new("Frame")
	frame.AnchorPoint = Vector2.new(0.5, 0.5)
	frame.Position = UDim2.fromScale(0.5, 0.5)
	frame.Size = UDim2.fromScale(scale, scale)
	frame.BackgroundColor3 = PANEL
	frame.BackgroundTransparency = 1
	frame.BorderSizePixel = 0
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(1, 0)
	corner.Parent = frame
	frame.Parent = parent
	return frame
end

local function ring(parent: Instance, scale: number, thickness: number, transparency: number): Frame
	local frame = circle(parent, scale)
	local stroke = Instance.new("UIStroke")
	stroke.Color = CYAN
	stroke.Thickness = thickness
	stroke.Transparency = transparency
	stroke.Parent = frame
	return frame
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

	local root = Instance.new("Frame")
	root.Name = "Radar"
	root.AnchorPoint = Vector2.new(0.5, 0)
	root.Position = UDim2.new(0.5, 0, 0, 8)
	root.BackgroundTransparency = 1
	root.Parent = gui

	local face = ring(root, 1, 2, 0)
	face.BackgroundTransparency = 0.25
	ring(face, 0.62, 1, 0.7)
	ring(face, 0.28, 1, 0.7)

	local sweep: { Frame } = {}
	for _, step in TRAIL do
		local line = Instance.new("Frame")
		line.AnchorPoint = Vector2.new(0.5, 0.5)
		line.Size = UDim2.new(0, 2, REACH, 0)
		line.BackgroundColor3 = CYAN
		line.BackgroundTransparency = step[2]
		line.BorderSizePixel = 0
		line.Parent = face
		table.insert(sweep, line)
	end

	local me = circle(face, 0.07)
	me.BackgroundColor3 = Color3.new(1, 1, 1)
	me.BackgroundTransparency = 0

	local caption = Instance.new("TextLabel")
	caption.Name = "Caption"
	caption.AnchorPoint = Vector2.new(0.5, 0)
	caption.Position = UDim2.new(0.5, 0, 1, 2)
	caption.Size = UDim2.new(2, 0, 0, 16)
	caption.BackgroundTransparency = 1
	caption.Font = Enum.Font.FredokaOne
	caption.TextSize = 13
	caption.TextColor3 = Color3.new(1, 1, 1)
	caption.TextStrokeTransparency = 0.3
	caption.Parent = root

	local dots: { Frame } = {}

	local function newDot(): Frame
		local dot = circle(face, 0.1)
		dot.BackgroundColor3 = SIGNAL
		dot.ZIndex = 2
		table.insert(dots, dot)
		return dot
	end

	return {
		SetVisible = function(visible: boolean)
			gui.Enabled = visible
		end,
		SetSize = function(pixels: number)
			root.Size = UDim2.fromOffset(pixels, pixels)
		end,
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
