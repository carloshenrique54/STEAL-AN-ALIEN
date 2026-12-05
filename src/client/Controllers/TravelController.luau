--!strict
-- Botões de teleporte: base e mercadores fixos. No teclado e mouse ficam em coluna no meio da
-- borda esquerda; no toque, numa linha abaixo dos menus. Somem durante o puxão. O cliente só pede.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config.Travel)
local TouchLayout = require(ReplicatedStorage.Shared.Logic.TouchLayout)
local NetClient = require(script.Parent.Parent.Net.NetClient)
local InputMode = require(script.Parent.Parent.State.InputMode)
local PullState = require(script.Parent.Parent.State.PullState)
local Icons = require(script.Parent.Parent.UI.Icons)
local Kit = require(script.Parent.Parent.UI.Kit)
local Theme = require(script.Parent.Parent.UI.Theme)

local WIDE = 124
local TALL = 44

local TravelController = {}

function TravelController:Start()
	local gui = Instance.new("ScreenGui")
	gui.Name = "TravelHud"
	gui.ResetOnSpawn = false
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling

	local holder = Instance.new("Frame")
	holder.Name = "Travel"
	holder.BackgroundTransparency = 1
	holder.AutomaticSize = Enum.AutomaticSize.XY
	local list = Instance.new("UIListLayout")
	list.SortOrder = Enum.SortOrder.LayoutOrder
	list.Padding = UDim.new(0, TouchLayout.Menu.Gap)
	list.Parent = holder
	holder.Parent = gui

	local parts: { { Button: Kit.Button, Icon: Frame, Label: TextLabel } } = {}
	for order, destination in Config.List do
		local button =
			Kit.Button(holder, destination.Id, Color3.fromHex(destination.Color), Theme.Radius.Small)
		button.Root.LayoutOrder = order
		local icon = Icons.new(button.Face, destination.Icon, UDim2.fromOffset(24, 24))
		local label =
			Kit.Label(button.Face, "Label", destination.Label, Theme.TextSize.Small, Theme.Colors.Text)
		label:SetAttribute("TextRoom", 2)
		button.Root.Activated:Connect(function()
			NetClient.Send("Travel", destination.Id)
		end)
		parts[order] = { Button = button, Icon = icon, Label = label }
	end

	local touch, pulling = false, false
	local function arrange()
		holder.Visible = not pulling
		list.FillDirection = if touch then Enum.FillDirection.Horizontal else Enum.FillDirection.Vertical
		holder.AnchorPoint = Vector2.new(0, if touch then 0 else 0.5)
		holder.Position = if touch
			then UDim2.fromOffset(TouchLayout.Menu.Left, TouchLayout.Travel.Top)
			else UDim2.new(0, 16, 0.5, 0)
		for _, part in parts do
			part.Button.Root.Size = if touch
				then UDim2.fromOffset(TouchLayout.Travel.Width, TouchLayout.Travel.Height)
				else UDim2.fromOffset(WIDE, TALL)
			-- No toque o ícone vai em cima do nome; na coluna, ao lado.
			part.Icon.Position = if touch then UDim2.new(0.5, -11, 0, 2) else UDim2.fromOffset(10, 9)
			part.Icon.Size = if touch then UDim2.fromOffset(22, 22) else UDim2.fromOffset(24, 24)
			part.Label.Position = if touch then UDim2.new(0, 0, 1, -17) else UDim2.fromOffset(40, 0)
			part.Label.Size = if touch then UDim2.new(1, 0, 0, 14) else UDim2.new(1, -46, 1, 0)
			part.Label.TextSize = if touch then Theme.TextSize.Tiny else Theme.TextSize.Small
		end
	end
	InputMode.Observe(function(value)
		touch = value
		arrange()
	end)
	PullState.Observe(function(value)
		pulling = value
		arrange()
	end)
	arrange()
	gui.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")
end

return TravelController
