--!strict
-- Tela de configurações: volume e bipe do Detector. Abre pelo menu, pela tecla P ou, no toque,
-- pelo botão CONFIG da coluna da esquerda.

local Players = game:GetService("Players")
local UserInputService = game:GetService("UserInputService")

local Takeover = require(script.Parent.Parent.Intro.Takeover)
local InputMode = require(script.Parent.Parent.State.InputMode)
local SettingsState = require(script.Parent.Parent.State.Settings)
local Widgets = require(script.Parent.Parent.UI.Widgets)

local Colors = Widgets.Colors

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

local function screen(name: string, order: number): ScreenGui
	local gui = Instance.new("ScreenGui")
	gui.Name = name
	gui.ResetOnSpawn = false
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	gui.DisplayOrder = order
	return gui
end

local function row(parent: Instance, name: string, y: number)
	local label = Widgets.FitLabel(parent, name, 17, Color3.new(1, 1, 1))
	label.Position = UDim2.fromOffset(18, y)
	label.Size = UDim2.new(1, -196, 0, 38)
end

local function control(parent: Instance, name: string, text: string, x: number, y: number, width: number)
	local new = Widgets.Button(parent, name, text, Colors.Cyan)
	new.AnchorPoint = Vector2.new(1, 0)
	new.Position = UDim2.new(1, x, 0, y)
	new.Size = UDim2.fromOffset(width, 38)
	new.TextSize = 18
	return new
end

local function buildWindow(playerGui: Instance): ScreenGui
	local gui = screen("SettingsHud", 22)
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

	local panel = Instance.new("Frame")
	panel.Name = "Window"
	panel.Active = true
	panel.AnchorPoint = Vector2.new(0.5, 0.5)
	panel.Position = UDim2.fromScale(0.5, 0.5)
	panel.Size = UDim2.fromOffset(360, 190)
	panel.BackgroundColor3 = Colors.Panel
	panel.ZIndex = 2
	Widgets.Round(panel, 14)
	local stroke = Instance.new("UIStroke")
	stroke.Color = Colors.Cyan
	stroke.Thickness = 2
	stroke.Parent = panel
	panel.Parent = gui

	local title = Widgets.Label(panel, "CONFIGURAÇÕES", 20, Colors.Cyan)
	title.Position = UDim2.fromOffset(18, 10)
	title.Size = UDim2.new(1, -70, 0, 28)

	local exit = control(panel, "Close", "X", -10, 8, 34)
	exit.Size = UDim2.fromOffset(34, 30)
	exit.BackgroundColor3 = Colors.Red
	exit.TextColor3 = Color3.new(1, 1, 1)

	row(panel, "Som do jogo", 52)
	local less = control(panel, "Less", "-", -132, 52, 42)
	local value = Widgets.Label(panel, "", 17, Colors.Yellow)
	value.Name = "Volume"
	value.AnchorPoint = Vector2.new(1, 0)
	value.Position = UDim2.new(1, -66, 0, 52)
	value.Size = UDim2.fromOffset(60, 38)
	value.TextXAlignment = Enum.TextXAlignment.Center
	local more = control(panel, "More", "+", -18, 52, 42)

	row(panel, "Bipe do Detector", 100)
	local detector = control(panel, "Detector", "", -18, 100, 156)

	local footer = Widgets.FitLabel(panel, "As escolhas ficam salvas no seu perfil.", 13, Colors.Muted)
	footer.Position = UDim2.new(0, 18, 1, -34)
	footer.Size = UDim2.new(1, -36, 0, 20)
	footer.TextXAlignment = Enum.TextXAlignment.Center

	local function close()
		gui.Enabled = false
	end
	shade.Activated:Connect(close)
	exit.Activated:Connect(close)
	less.Activated:Connect(function()
		SettingsState.StepVolume(-1)
	end)
	more.Activated:Connect(function()
		SettingsState.StepVolume(1)
	end)
	detector.Activated:Connect(SettingsState.ToggleDetectorSound)
	SettingsState.Observe(function()
		value.Text = `{SettingsState.Volume()}%`
		detector.Text = if SettingsState.DetectorSound() then "LIGADO" else "DESLIGADO"
		detector.BackgroundColor3 = if SettingsState.DetectorSound() then Colors.Green else Colors.Disabled
	end)

	gui.Parent = playerGui
	return gui
end

-- Botão de toque, na linha do radar (coluna da esquerda, abaixo do CATÁLOGO).
local function buildButton(player: Player, playerGui: Instance)
	local gui = screen("SettingsButton", 0)
	local new = Widgets.Button(gui, "Open", "CONFIG", Colors.Cyan)
	new.Size = UDim2.fromOffset(72, 36)
	new.TextSize = 15
	new.Activated:Connect(toggle)

	local function place()
		new.Position = UDim2.fromOffset(if player:GetAttribute("Gadget_Radar") == true then 94 else 16, 150)
	end
	player:GetAttributeChangedSignal("Gadget_Radar"):Connect(place)
	place()
	InputMode.Observe(function(touch)
		new.Visible = touch
	end)
	gui.Parent = playerGui
end

function SettingsController:Start()
	local player = Players.LocalPlayer
	local playerGui = player:WaitForChild("PlayerGui")
	window = buildWindow(playerGui)
	buildButton(player, playerGui)
	UserInputService.InputBegan:Connect(function(input, processed)
		if not processed and input.KeyCode == Enum.KeyCode.P then
			toggle()
		end
	end)
end

return SettingsController
