--!strict
-- A logo do jogo (Config/Intro.Logo, imagem 2:1), na tela inicial e no fim da abertura: balança
-- de leve na frente de um clarão verde com feixes girando devagar. Sem o id da imagem, o nome do
-- jogo escrito numa placa.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local Config = require(ReplicatedStorage.Shared.Config.Intro)
local Accessibility = require(script.Parent.Parent.State.Accessibility)
local Kit = require(script.Parent.Kit)
local Plate = require(script.Parent.Plate)
local Theme = require(script.Parent.Theme)

local PLATE_TEXT = 56
local LIGHT = Color3.fromRGB(150, 255, 70)
local BEAMS = 7
-- Em alturas da logo.
local BEAM_WIDTH = 0.13
local BEAM_LENGTH = 2.3
-- Círculos do clarão: tamanho (em alturas da logo) e transparência.
local GLOWS = { { 1.35, 0.92 }, { 1, 0.9 }, { 0.65, 0.86 } }
local BEAM_TURN = 9 -- graus por segundo
local BEAM_BLINK = 1.7
local SWAY_DEGREES = 3.5
local SWAY_SECONDS = 2.8
local BREATH = 0.025
local ENTER_FROM = 0.08
local ENTER_SECONDS = 0.9

local Logo = {}

local function centered(parent: Instance, name: string, width: number, height: number): Frame
	local frame = Instance.new("Frame")
	frame.Name = name
	frame.AnchorPoint = Vector2.new(0.5, 0.5)
	frame.Position = UDim2.fromScale(0.5, 0.5)
	frame.SizeConstraint = Enum.SizeConstraint.RelativeYY
	frame.Size = UDim2.fromScale(width, height)
	frame.BackgroundColor3 = LIGHT
	frame.BorderSizePixel = 0
	frame.Parent = parent
	return frame
end

-- As luzes atrás: o clarão redondo e os feixes que saem do meio para os dois lados.
local function lights(parent: Instance): { Frame }
	for index, glow in GLOWS do
		local circle = centered(parent, `Glow{index}`, glow[1] * 1.5, glow[1])
		circle.BackgroundTransparency = glow[2]
		Kit.Corner(circle, Theme.Radius.Round)
	end
	local beams = {}
	for index = 1, BEAMS do
		local beam = centered(parent, `Beam{index}`, BEAM_WIDTH, BEAM_LENGTH)
		local fade = Instance.new("UIGradient")
		fade.Rotation = 90
		fade.Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 1),
			NumberSequenceKeypoint.new(0.28, 0.65),
			NumberSequenceKeypoint.new(0.5, 0.2),
			NumberSequenceKeypoint.new(0.72, 0.65),
			NumberSequenceKeypoint.new(1, 1),
		})
		fade.Parent = beam
		table.insert(beams, beam)
	end
	return beams
end

local function drawing(parent: Instance): GuiObject
	if Config.Logo ~= "" then
		local image = Instance.new("ImageLabel")
		image.Name = "Image"
		image.BackgroundTransparency = 1
		image.Image = Config.Logo
		image.ScaleType = Enum.ScaleType.Fit
		image.Size = UDim2.fromScale(1, 1)
		image.Parent = parent
		return image
	end
	local plate = Instance.new("Frame")
	plate.Name = "Plate"
	plate.Size = UDim2.new(1, -8, 0.6, 0)
	Plate.Paint(plate, Plate.Background, 18, Theme.Colors.Warning)
	plate.Parent = parent
	local name = Plate.Words(plate, "Name", Config.Title, PLATE_TEXT, Theme.Colors.Light)
	name.Position = UDim2.fromOffset(12, 6)
	name.Size = UDim2.new(1, -24, 1, -12)
	Kit.Inked(name)
	name.TextColor3 = Theme.Colors.Warning
	return plate
end

-- Entrada: cresce do pequeno ao tamanho, passando um pouco do ponto. Cresce em volta do
-- AnchorPoint do quadro.
function Logo.Enter(holder: Frame)
	if Accessibility.ReducedMotion() then
		return
	end
	local scale = Instance.new("UIScale")
	scale.Scale = ENTER_FROM
	scale.Parent = holder
	local grow =
		TweenService:Create(scale, TweenInfo.new(ENTER_SECONDS, Enum.EasingStyle.Back), { Scale = 1 })
	grow:Play()
	grow.Completed:Connect(function()
		scale:Destroy()
	end)
end

-- Ocupa o quadro devolvido; posição e tamanho dele ficam com quem chama.
function Logo.new(parent: Instance): Frame
	local holder = Instance.new("Frame")
	holder.Name = "Logo"
	holder.BackgroundTransparency = 1

	local behind = Instance.new("Frame")
	behind.Name = "Lights"
	behind.BackgroundTransparency = 1
	behind.Size = UDim2.fromScale(1, 1)
	behind.Parent = holder
	local beams = lights(behind)

	local art = drawing(holder)
	art.ZIndex = 2
	art.AnchorPoint = Vector2.new(0.5, 0.5)
	art.Position = UDim2.fromScale(0.5, 0.5)
	local scale = Instance.new("UIScale")
	scale.Parent = art

	local function pose(seconds: number)
		local sway = seconds / SWAY_SECONDS * 2 * math.pi
		art.Rotation = math.sin(sway) * SWAY_DEGREES
		scale.Scale = 1 + math.sin(sway * 2) * BREATH
		for index, beam in beams do
			beam.Rotation = (index - 1) * 180 / BEAMS + seconds * BEAM_TURN
			-- Cada feixe pisca no seu tempo.
			beam.BackgroundTransparency = 0.2 + 0.25 * math.sin(seconds * BEAM_BLINK + index * 2.1)
		end
	end
	pose(0)

	local started = os.clock()
	local moving = RunService.RenderStepped:Connect(function()
		pose(if Accessibility.ReducedMotion() then 0 else os.clock() - started)
	end)
	holder.Destroying:Connect(function()
		moving:Disconnect()
	end)

	holder.Parent = parent
	return holder
end

return Logo
