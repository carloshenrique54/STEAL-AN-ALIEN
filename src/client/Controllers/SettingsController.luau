--!strict
-- Tela de configurações: volume, bipe do Detector e cenas animadas. Abre pelo menu, pela tecla P ou pela
-- engrenagem no topo do Laboratório.

local Players = game:GetService("Players")
local UserInputService = game:GetService("UserInputService")

local Takeover = require(script.Parent.Parent.Intro.Takeover)
local SettingsState = require(script.Parent.Parent.State.Settings)
local Icons = require(script.Parent.Parent.UI.Icons)
local Theme = require(script.Parent.Parent.UI.Theme)
local Window = require(script.Parent.Parent.UI.Window)

local Colors = Theme.Colors
local ROW_HEIGHT = 60
local STEP_WIDTH = 52
local VALUE_WIDTH = 60
local TOGGLE_WIDTH = STEP_WIDTH * 2 + VALUE_WIDTH
local FOOTER_HEIGHT = 28

local SettingsController = {}

local window: ScreenGui? = nil

function SettingsController.Open()
	if window then
		window.Enabled = true
	end
end

local function toggle()
	if window then
		window.Enabled = not window.Enabled
	end
end

local function row(parent: Instance, name: string, title: string, index: number): Frame
	local card = Window.Card(parent, name, index, ROW_HEIGHT)
	card.Position = UDim2.fromOffset(12, Window.ContentTop + (index - 1) * (ROW_HEIGHT + 8))
	card.Size = UDim2.new(1, -24, 0, ROW_HEIGHT)
	local label = Window.Text(card, "Title", title, Theme.TextSize.Body, Colors.Text)
	label.Position = UDim2.fromOffset(14, 0)
	label.Size = UDim2.new(1, -(TOGGLE_WIDTH + 30), 1, 0)
	return card
end

local function step(card: Frame, name: string, icon: string, offset: number): Window.Action
	local button = Window.Action(card, name, "", Colors.Accent)
	Window.AtRight(button, offset, STEP_WIDTH)
	local drawing = Icons.new(button.Face, icon, UDim2.fromOffset(24, 24))
	drawing.AnchorPoint = Vector2.new(0.5, 0.5)
	drawing.Position = UDim2.fromScale(0.5, 0.5)
	return button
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

	local height = Window.ContentTop + 3 * (ROW_HEIGHT + 8) + FOOTER_HEIGHT
	local panel = Window.new(gui, "Window", "Configurações", UDim2.fromOffset(400, height))
	panel.Root.ZIndex = 2

	local sound = row(panel.Root, "Sound", "Som do jogo", 1)
	local less = step(sound, "Less", "Minus", 8 + STEP_WIDTH + VALUE_WIDTH)
	local value = Window.Text(sound, "Volume", "", Theme.TextSize.Body, Colors.Text)
	value.TextXAlignment = Enum.TextXAlignment.Center
	value.AnchorPoint = Vector2.new(1, 0)
	value.Position = UDim2.new(1, -(8 + STEP_WIDTH), 0, 0)
	value.Size = UDim2.new(0, VALUE_WIDTH, 1, 0)
	local more = step(sound, "More", "Plus", 8)

	local beep = row(panel.Root, "Beep", "Bipe do Detector", 2)
	local detector = Window.Action(beep, "Detector", "", Colors.Positive)
	Window.AtRight(detector, 8, TOGGLE_WIDTH)

	local scenes = row(panel.Root, "Scenes", "Cenas animadas", 3)
	local animations = Window.Action(scenes, "Animations", "", Colors.Positive)
	Window.AtRight(animations, 8, TOGGLE_WIDTH)

	local footer = Window.Text(
		panel.Root,
		"Footer",
		"As escolhas ficam salvas no seu perfil.",
		Theme.TextSize.Tiny,
		Colors.TextMuted
	)
	footer.TextXAlignment = Enum.TextXAlignment.Center
	footer.Position = UDim2.new(0, 16, 1, -FOOTER_HEIGHT)
	footer.Size = UDim2.new(1, -32, 0, 18)

	local function close()
		gui.Enabled = false
	end
	shade.Activated:Connect(close)
	panel.Close.Activated:Connect(close)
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

	gui.Parent = playerGui
	return gui
end

function SettingsController:Start()
	window = buildWindow(Players.LocalPlayer:WaitForChild("PlayerGui"))
	UserInputService.InputBegan:Connect(function(input, processed)
		if not processed and input.KeyCode == Enum.KeyCode.P then
			toggle()
		end
	end)
end

return SettingsController
