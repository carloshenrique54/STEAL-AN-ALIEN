--!strict
-- Correr: no teclado, segurar Shift; no toque, um botão que liga e desliga, perto do Arpão. A barra
-- de fôlego (UI/StaminaMeter) lê o atributo Stamina; quem decide a velocidade é o servidor.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")

local Movement = require(ReplicatedStorage.Shared.Config.Movement)
local NetClient = require(script.Parent.Parent.Net.NetClient)
local InputMode = require(script.Parent.Parent.State.InputMode)
local PullState = require(script.Parent.Parent.State.PullState)
local TheftState = require(script.Parent.Parent.State.TheftState)
local TouchSlots = require(script.Parent.Parent.State.TouchSlots)
local Icons = require(script.Parent.Parent.UI.Icons)
local Kit = require(script.Parent.Parent.UI.Kit)
local Plate = require(script.Parent.Parent.UI.Plate)
local StaminaMeter = require(script.Parent.Parent.UI.StaminaMeter)
local Theme = require(script.Parent.Parent.UI.Theme)

local Colors = Theme.Colors

-- Quanto a barra do teclado ainda fica na tela depois de encher.
local LINGER_SECONDS = 0.8

local player = Players.LocalPlayer

local SprintController = {}

local function isShift(input: InputObject): boolean
	return input.KeyCode == Enum.KeyCode.LeftShift or input.KeyCode == Enum.KeyCode.RightShift
end

function SprintController:Start()
	local gui = Instance.new("ScreenGui")
	gui.Name = "SprintHud"
	gui.ResetOnSpawn = false
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling

	local button = Kit.Button(gui, "RunButton", Plate.Background, Theme.Radius.Round)
	button.Root.AnchorPoint = Vector2.new(1, 1)
	local icon = Icons.new(button.Face, "Skip", UDim2.fromScale(0.46, 0.46))
	icon.AnchorPoint = Vector2.new(0.5, 0.5)
	icon.Position = UDim2.fromScale(0.5, 0.5)
	local ring = StaminaMeter.Ring(button.Face)

	-- No teclado a barra aparece quando o fôlego é gasto e some um pouco depois de encher.
	local bar = StaminaMeter.Bar(gui)
	bar.Place(UDim2.fromScale(0.5, 0.74))

	local held: { [Enum.KeyCode]: boolean } = {}
	local toggled = false
	local sent = false
	local touch = false

	local function stamina(): number
		local value = player:GetAttribute("Stamina")
		return if type(value) == "number" then value else 1
	end

	local tired = false
	local barShown = false
	local fullSince = 0

	local function showBar(value: boolean)
		barShown = value
		bar.Show(value)
	end

	local function draw()
		local value = stamina()
		if value <= 0 then
			tired = true
		elseif value >= Movement.RestartFraction then
			tired = false
		end
		ring.Draw(value, tired)
		bar.Draw(value, tired)
		if touch then
			fullSince = 0
			showBar(false)
		elseif value < 1 then
			fullSince = 0
			showBar(true)
		elseif barShown and fullSince == 0 then
			local since = os.clock()
			fullSince = since
			task.delay(LINGER_SECONDS, function()
				if fullSince == since then
					showBar(false)
				end
			end)
		end
		button.Root.Visible = touch and not PullState.IsActive() and not TheftState.IsCarrying()
		button.Face.BackgroundColor3 = if toggled then Colors.Accent else Plate.Background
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
