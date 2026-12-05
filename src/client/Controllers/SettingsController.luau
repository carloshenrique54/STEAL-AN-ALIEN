--!strict
-- Configurações: volume, bipe do Detector e cenas animadas. No jogo são uma aba do menu do
-- relógio (tecla P); na tela inicial, uma janela própria por cima do menu.

local Players = game:GetService("Players")

local Takeover = require(script.Parent.Parent.Intro.Takeover)
local SettingsState = require(script.Parent.Parent.State.Settings)
local Icons = require(script.Parent.Parent.UI.Icons)
local Plate = require(script.Parent.Parent.UI.Plate)
local Theme = require(script.Parent.Parent.UI.Theme)
local Watch = require(script.Parent.Parent.UI.Watch)
local Window = require(script.Parent.Parent.UI.Window)

local Colors = Theme.Colors
local ROW_HEIGHT = 56
local STEP_WIDTH = 52
local VALUE_WIDTH = 60
local TOGGLE_WIDTH = STEP_WIDTH * 2 + VALUE_WIDTH
-- A janela da tela inicial no tamanho que mostra os três ajustes; em tela baixa a lista rola.
local WINDOW_SIZE = Vector2.new(440, 320)
local TIP = "Ajuste do seu jeito, chefe. Fica salvo no seu perfil."

local SettingsController = {}

local window: ScreenGui? = nil

function SettingsController.Open()
	if window then
		window.Enabled = true
	end
end

local function title(card: Frame, content: string)
	local label = Window.Text(card, "Title", content, Theme.TextSize.Body, Colors.Light)
	label.Position = UDim2.fromOffset(14, 0)
	label.Size = UDim2.new(1, -(TOGGLE_WIDTH + 30), 1, 0)
end

local function step(card: Frame, name: string, icon: string, offset: number): Window.Action
	local button = Window.Action(card, name, "", Colors.Accent)
	Window.AtRight(button, offset, STEP_WIDTH)
	local drawing = Icons.new(button.Face, icon, UDim2.fromOffset(24, 24))
	drawing.AnchorPoint = Vector2.new(0.5, 0.5)
	drawing.Position = UDim2.fromScale(0.5, 0.5)
	return button
end

-- Os três ajustes, numa lista de cartões dentro de `content`.
local function controls(content: Instance)
	local list = Window.List(content, 0, 0)
	list.Position = UDim2.fromOffset(0, 0)
	list.Size = UDim2.fromScale(1, 1)
	list.ScrollBarImageColor3 = Plate.Soft

	local function row(name: string, index: number): Frame
		local card = Instance.new("Frame")
		card.Name = name
		card.LayoutOrder = index
		card.Size = UDim2.new(1, 0, 0, ROW_HEIGHT)
		Plate.Paint(card, Plate.Sheet, 12, nil, Theme.Stroke.Thin)
		card.Parent = list
		return card
	end

	local sound = row("Sound", 1)
	title(sound, "Som do jogo")
	local less = step(sound, "Less", "Minus", 8 + STEP_WIDTH + VALUE_WIDTH)
	local value = Window.Text(sound, "Volume", "", Theme.TextSize.Body, Colors.Light)
	value.TextXAlignment = Enum.TextXAlignment.Center
	value.AnchorPoint = Vector2.new(1, 0)
	value.Position = UDim2.new(1, -(8 + STEP_WIDTH), 0, 0)
	value.Size = UDim2.new(0, VALUE_WIDTH, 1, 0)
	local more = step(sound, "More", "Plus", 8)

	local beep = row("Beep", 2)
	title(beep, "Bipe do Detector")
	local detector = Window.Action(beep, "Detector", "", Colors.Positive)
	Window.AtRight(detector, 8, TOGGLE_WIDTH)

	local scenes = row("Scenes", 3)
	title(scenes, "Cenas animadas")
	local animations = Window.Action(scenes, "Animations", "", Colors.Positive)
	Window.AtRight(animations, 8, TOGGLE_WIDTH)

	less.Root.Activated:Connect(function()
		SettingsState.StepVolume(-1)
	end)
	more.Root.Activated:Connect(function()
		SettingsState.StepVolume(1)
	end)
	detector.Root.Activated:Connect(SettingsState.ToggleDetectorSound)
	animations.Root.Activated:Connect(SettingsState.ToggleAnimations)
	SettingsState.Observe(function()
		local scenesOn = SettingsState.Animations()
		animations.Paint(if scenesOn then "LIGADO" else "DESLIGADO", Colors.Positive, scenesOn)
		value.Text = `{SettingsState.Volume()}%`
		local on = SettingsState.DetectorSound()
		detector.Paint(if on then "LIGADO" else "DESLIGADO", Colors.Positive, on)
	end)
end

local function buildTab(content: Frame): Watch.View
	controls(content)
	return {
		Bip = function()
			return TIP
		end,
	}
end

local function buildWindow(playerGui: Instance): ScreenGui
	local gui = Instance.new("ScreenGui")
	gui.Name = "SettingsHud"
	gui.ResetOnSpawn = false
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	gui.DisplayOrder = 22
	gui.IgnoreGuiInset = true
	gui.Enabled = false
	-- Também é usada por cima do menu.
	gui:SetAttribute(Takeover.Attribute, true)

	-- Fundo: tocar fora fecha, e nada vaza para o que está atrás.
	local shade = Instance.new("TextButton")
	shade.Name = "Shade"
	shade.AutoButtonColor = false
	shade.Text = ""
	shade.Size = UDim2.fromScale(1, 1)
	shade.BackgroundColor3 = Color3.new(0, 0, 0)
	shade.BackgroundTransparency = 0.45
	shade.BorderSizePixel = 0
	shade.Parent = gui

	local panel = Plate.Window(gui, {
		Name = "Window",
		Title = "Configurações",
		Icon = "Gear",
		Size = UDim2.new(1, -16, 1, -8),
		MaxSize = WINDOW_SIZE,
		Accent = Colors.Accent,
		Tip = true,
	})
	panel.Root.ZIndex = 2
	panel.Say(TIP)
	controls(panel.Body)

	local function close()
		gui.Enabled = false
	end
	shade.Activated:Connect(close)
	panel.Close.Activated:Connect(close)

	gui.Parent = playerGui
	return gui
end

function SettingsController:Start()
	window = buildWindow(Players.LocalPlayer:WaitForChild("PlayerGui"))
	Watch.Add({ Id = "Settings", Label = "CONFIGURAÇÕES", Order = 2, Build = buildTab })
end

return SettingsController
