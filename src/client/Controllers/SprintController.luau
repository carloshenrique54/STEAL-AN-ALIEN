--!strict
-- Correr: no teclado, segurar Shift; no toque, um botão que liga e desliga, perto do Arpão. A barra
-- de fôlego lê o atributo Stamina; quem decide a velocidade é o servidor.

local Players = game:GetService("Players")
local UserInputService = game:GetService("UserInputService")

local NetClient = require(script.Parent.Parent.Net.NetClient)
local InputMode = require(script.Parent.Parent.State.InputMode)
local PullState = require(script.Parent.Parent.State.PullState)
local TheftState = require(script.Parent.Parent.State.TheftState)
local TouchSlots = require(script.Parent.Parent.State.TouchSlots)
local Icons = require(script.Parent.Parent.UI.Icons)
local Kit = require(script.Parent.Parent.UI.Kit)
local Theme = require(script.Parent.Parent.UI.Theme)

local Colors = Theme.Colors

local player = Players.LocalPlayer

local SprintController = {}

local function isShift(input: InputObject): boolean
	return input.KeyCode == Enum.KeyCode.LeftShift or input.KeyCode == Enum.KeyCode.RightShift
end

-- Trilho escuro com o preenchimento do fôlego; devolve o trilho e o preenchimento.
local function bar(parent: Instance): (Frame, Frame)
	local track = Kit.Panel(parent, "Stamina", Colors.Line, Theme.Radius.Round)
	local fill = Instance.new("Frame")
	fill.Name = "Fill"
	fill.BorderSizePixel = 0
	fill.Size = UDim2.fromScale(1, 1)
	Kit.Corner(fill, Theme.Radius.Round)
	fill.Parent = track
	return track, fill
end

function SprintController:Start()
	local gui = Instance.new("ScreenGui")
	gui.Name = "SprintHud"
	gui.ResetOnSpawn = false
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling

	local button = Kit.Button(gui, "RunButton", Colors.SurfaceRaised, Theme.Radius.Round)
	button.Root.AnchorPoint = Vector2.new(1, 1)
	local icon = Icons.new(button.Face, "Skip", UDim2.fromScale(0.56, 0.56))
	icon.AnchorPoint = Vector2.new(0.5, 0.5)
	icon.Position = UDim2.fromScale(0.5, 0.44)
	local touchTrack, touchFill = bar(button.Face)
	touchTrack.AnchorPoint = Vector2.new(0.5, 0.5)
	touchTrack.Position = UDim2.fromScale(0.5, 0.8)
	touchTrack.Size = UDim2.new(0.56, 0, 0, 6)
	touchTrack.ZIndex = 10

	-- No teclado a barra só aparece enquanto o fôlego não está cheio.
	local keyTrack, keyFill = bar(gui)
	keyTrack.AnchorPoint = Vector2.new(0.5, 1)
	keyTrack.Position = UDim2.fromScale(0.5, 0.74)
	keyTrack.Size = UDim2.fromOffset(180, 10)

	local held: { [Enum.KeyCode]: boolean } = {}
	local toggled = false
	local sent = false
	local touch = false

	local function stamina(): number
		local value = player:GetAttribute("Stamina")
		return if type(value) == "number" then value else 1
	end

	local function draw()
		local value = stamina()
		local color = if value > 0.25 then Colors.Positive else Colors.Warning
		for _, fill in { touchFill, keyFill } do
			fill.Size = UDim2.fromScale(value, 1)
			fill.BackgroundColor3 = color
			fill.Visible = value > 0
		end
		keyTrack.Visible = not touch and value < 1
		button.Root.Visible = touch and not PullState.IsActive() and not TheftState.IsCarrying()
		button.Face.BackgroundColor3 = if toggled then Colors.Accent else Colors.SurfaceRaised
	end

	local function send()
		local wants = toggled or next(held) ~= nil
		if wants ~= sent then
			sent = wants
			NetClient.Send("Sprint", wants)
		end
		draw()
	end

	button.Root.Activated:Connect(function()
		toggled = not toggled
		send()
	end)
	UserInputService.InputBegan:Connect(function(input)
		if isShift(input) and not UserInputService:GetFocusedTextBox() then
			held[input.KeyCode] = true
			send()
		end
	end)
	UserInputService.InputEnded:Connect(function(input)
		if isShift(input) then
			held[input.KeyCode] = nil
			send()
		end
	end)
	-- Trocar de janela com o Shift apertado não deixa o jogador correndo para sempre.
	UserInputService.WindowFocusReleased:Connect(function()
		table.clear(held)
		send()
	end)

	InputMode.Observe(function(value)
		touch = value
		if not touch then
			toggled = false
		end
		send()
	end)
	TouchSlots.Observe(function(layout)
		button.Root.Position = TouchSlots.Position(layout.Run)
		button.Root.Size = TouchSlots.Size(layout.Run)
	end)
	PullState.Observe(draw)
	TheftState.Observe(draw)
	player:GetAttributeChangedSignal("Stamina"):Connect(draw)

	gui.Parent = player:WaitForChild("PlayerGui")
end

return SprintController
