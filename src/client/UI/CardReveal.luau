--!strict
-- A carta se revela: só o desenho gira no meio da tela (a largura encolhe e abre, trocando verso
-- e frente), para de frente com um brilho, vai para o lugar dele e a ficha abre para o lado, com
-- os textos entrando em sequência. Um toque pula para o fim.

local RunService = game:GetService("RunService")
local SoundService = game:GetService("SoundService")
local TweenService = game:GetService("TweenService")

local Audio = require(script.Parent.Parent.State.Audio)
local AlienCard = require(script.Parent.AlienCard)
local Icons = require(script.Parent.Icons)
local Kit = require(script.Parent.Kit)
local Theme = require(script.Parent.Theme)

local Colors = Theme.Colors

local SPIN_SECONDS = 0.85
-- Meias voltas: começa no verso e, sendo ímpar, termina na frente.
local HALF_TURNS = 3
local TILT = 7
local HOLD_SECONDS = 0.35
local OPEN_SECONDS = 0.35
local STAGGER = 0.09
local SLIDE = 40
-- Tecla macia (Pro Sound Effects, 9113146615) em tom grave, para cada virada; "Electric Whoosh
-- Bys" (Pro Sound Effects, 9125517884) ao abrir; o brilho é um som do próprio Roblox.
local FLIP_SOUND = "rbxassetid://9113146615"
local OPEN_SOUND = "rbxassetid://9125517884"
local SHINE_SOUND = "rbxasset://sounds/electronicpingshort.wav"

local CardReveal = {}

local function play(id: string, volume: number, pitch: number)
	local sound = Instance.new("Sound")
	sound.SoundId = id
	sound.Volume = volume
	sound.PlaybackSpeed = pitch
	Audio.Add(sound)
	sound.Parent = SoundService
	sound:Play()
	task.delay(2, function()
		sound:Destroy()
	end)
end

local function smooth(part: number): number
	return 1 - (1 - part) ^ 3
end

function CardReveal.Play(gui: ScreenGui, card: AlienCard.Card, speciesId: string)
	local root = card.Panel.Root
	local home = root.Position
	-- Fora da tela, mas desenhada: assim dá para medir onde o desenho vai ficar.
	root.Position = home + UDim2.fromScale(0, 3)

	local layer = Instance.new("TextButton")
	layer.Name = "Reveal"
	layer.AutoButtonColor = false
	layer.Text = ""
	layer.BackgroundTransparency = 1
	layer.Size = UDim2.fromScale(1, 1)
	layer.ZIndex = 20
	layer.Parent = gui

	local color = AlienCard.ColorOf(speciesId)
	local drawer = Kit.Panel(layer, "Drawer", AlienCard.Background, Theme.Radius.Large)
	drawer.Visible = false

	local flip = Kit.Panel(layer, "Card", color, Theme.Radius.Large)
	flip.AnchorPoint = Vector2.new(0.5, 0.5)
	flip.Position = UDim2.fromScale(0.5, 0.5)
	flip.ZIndex = 2

	local front = Instance.new("Frame")
	front.Name = "Front"
	front.BackgroundTransparency = 1
	front.Size = UDim2.fromScale(1, 1)
	front.Visible = false
	front.Parent = flip
	AlienCard.Picture(front, speciesId)

	local back = Instance.new("Frame")
	back.Name = "Back"
	back.BackgroundTransparency = 1
	back.Size = UDim2.fromScale(1, 1)
	back.Parent = flip
	local mark = Icons.new(back, "Star", UDim2.fromScale(0.5, 0.5), Colors.Light)
	mark.AnchorPoint = Vector2.new(0.5, 0.5)
	mark.Position = UDim2.fromScale(0.5, 0.5)

	local shine = Instance.new("Frame")
	shine.Name = "Shine"
	shine.BackgroundColor3 = Colors.Light
	shine.BackgroundTransparency = 1
	shine.BorderSizePixel = 0
	shine.Size = UDim2.fromScale(1, 1)
	shine.ZIndex = 3
	Kit.Corner(shine, Theme.Radius.Large)
	shine.Parent = flip

	local height = math.min(gui.AbsoluteSize.Y * 0.72, 300)
	local width = height * AlienCard.Ratio

	local started = os.clock()
	local phase = "Spin"
	local turns = 0
	local connection: RBXScriptConnection
	local tweens: { Tween } = {}

	local function tween(object: Instance, seconds: number, goal: { [string]: any }, style: Enum.EasingStyle?)
		local new = TweenService:Create(object, TweenInfo.new(seconds, style or Enum.EasingStyle.Quad), goal)
		table.insert(tweens, new)
		new:Play()
	end

	-- Mostra a janela pronta, com os textos entrando um depois do outro.
	local function finish(quick: boolean)
		if phase == "Done" then
			return
		end
		phase = "Done"
		connection:Disconnect()
		for _, running in tweens do
			running:Cancel()
		end
		root.Position = home
		layer:Destroy()
		if quick then
			return
		end
		for index, block in card.Blocks do
			local place = block.Position
			block.Position = place - UDim2.fromOffset(SLIDE, 0)
			block.Visible = false
			task.delay((index - 1) * STAGGER, function()
				if block.Parent then
					block.Visible = true
					TweenService
						:Create(block, TweenInfo.new(0.22, Enum.EasingStyle.Back), { Position = place })
						:Play()
				end
			end)
		end
	end

	local function open()
		phase = "Open"
		started = os.clock()
		play(OPEN_SOUND, 0.35, 1.4)
		local origin = gui.AbsolutePosition
		local offset = Vector2.new(0, root.AbsolutePosition.Y - origin.Y)
		-- A janela está três telas abaixo: desconta essa distância.
		local panelAt = root.AbsolutePosition - origin - Vector2.new(0, 3 * gui.AbsoluteSize.Y)
		local artAt = card.Art.AbsolutePosition - origin - Vector2.new(0, 3 * gui.AbsoluteSize.Y)
		local artSize = card.Art.AbsoluteSize
		offset = artAt + artSize / 2

		drawer.Visible = true
		drawer.Position = UDim2.new(0.5, -width / 2, 0.5, -height / 2)
		drawer.Size = UDim2.fromOffset(width, height)
		tween(drawer, OPEN_SECONDS, {
			Position = UDim2.fromOffset(panelAt.X, panelAt.Y),
			Size = UDim2.fromOffset(root.AbsoluteSize.X, root.AbsoluteSize.Y),
		}, Enum.EasingStyle.Back)
		tween(flip, OPEN_SECONDS, {
			Position = UDim2.fromOffset(offset.X, offset.Y),
			Size = UDim2.fromOffset(artSize.X, artSize.Y),
		})
	end

	layer.Activated:Connect(function()
		finish(true)
	end)

	connection = RunService.RenderStepped:Connect(function()
		-- A janela foi fechada por um puxão ou um alarme.
		if not gui.Parent or not gui.Enabled then
			finish(true)
			return
		end
		local time = os.clock() - started
		if phase == "Spin" then
			local part = math.min(time / SPIN_SECONDS, 1)
			local angle = smooth(part) * HALF_TURNS * math.pi
			local facing = math.cos(angle)
			front.Visible = facing < 0
			back.Visible = facing >= 0
			local grow = 0.6 + 0.4 * smooth(part)
			flip.Size = UDim2.fromOffset(math.max(width * math.abs(facing) * grow, 6), height * grow)
			flip.Rotation = math.sin(angle) * TILT
			local passed = math.floor(angle / math.pi + 0.5)
			if passed > turns then
				turns = passed
				play(FLIP_SOUND, 0.6, 0.55 + 0.12 * turns)
			end
			if part >= 1 then
				phase = "Hold"
				started = os.clock()
				flip.Rotation = 0
				play(SHINE_SOUND, 0.5, 1.5)
				shine.BackgroundTransparency = 0.1
				tween(shine, HOLD_SECONDS, { BackgroundTransparency = 1 })
			end
		elseif phase == "Hold" then
			local pop = 1 + math.sin(math.min(time / HOLD_SECONDS, 1) * math.pi) * 0.08
			flip.Size = UDim2.fromOffset(width * pop, height * pop)
			if time >= HOLD_SECONDS then
				open()
			end
		elseif phase == "Open" and time >= OPEN_SECONDS then
			finish(false)
		end
	end)
end

return CardReveal
