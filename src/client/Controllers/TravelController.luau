--!strict
-- Botões de teleporte: base e mercadores fixos. No teclado e mouse ficam em coluna no meio da
-- borda esquerda; no toque, numa linha abaixo dos menus. Somem durante o puxão e com o menu do
-- relógio aberto (o personagem olhando o holograma fica desse lado). O cliente só pede.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config.Travel)
local TouchLayout = require(ReplicatedStorage.Shared.Logic.TouchLayout)
local NetClient = require(script.Parent.Parent.Net.NetClient)
local InputMode = require(script.Parent.Parent.State.InputMode)
local PullState = require(script.Parent.Parent.State.PullState)
local Icons = require(script.Parent.Parent.UI.Icons)
local Kit = require(script.Parent.Parent.UI.Kit)
local Plate = require(script.Parent.Parent.UI.Plate)
local Theme = require(script.Parent.Parent.UI.Theme)
local Watch = require(script.Parent.Parent.UI.Watch)

local WIDE = 168
local TALL = 56
local ART = 40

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

	-- No desenho da carta: placa azul-escura com o desenho numa moldura da cor do destino.
	type Part = { Button: Kit.Button, Art: Frame, Label: TextLabel, Detail: TextLabel }
	local parts: { Part } = {}
	for order, destination in Config.List do
		local color = Color3.fromHex(destination.Color)
		local button = Kit.Button(holder, destination.Id, Plate.Background, Theme.Radius.Small)
		button.Root.LayoutOrder = order
		local edge = button.Face:FindFirstChildOfClass("UIStroke")
		if edge then
			edge.Color = color
		end
		local art = Plate.Art(button.Face, "Art", color, 10)
		local icon = Icons.new(art, destination.Icon, UDim2.new(1, -10, 1, -10))
		icon.AnchorPoint = Vector2.new(0.5, 0.5)
		icon.Position = UDim2.fromScale(0.5, 0.5)
		icon.ZIndex = 2
		local label =
			Plate.Words(button.Face, "Label", destination.Label, Theme.TextSize.Body, Theme.Colors.Light)
		Kit.Inked(label)
		local detail = Plate.Words(button.Face, "Detail", destination.Detail, Theme.TextSize.Tiny, Plate.Soft)
		button.Root.Activated:Connect(function()
			NetClient.Send("Travel", destination.Id)
		end)
		parts[order] = { Button = button, Art = art, Label = label, Detail = detail }
	end

	local touch, pulling, watching = false, false, false
	local function arrange()
		holder.Visible = not pulling and not watching
		list.FillDirection = if touch then Enum.FillDirection.Horizontal else Enum.FillDirection.Vertical
		holder.AnchorPoint = Vector2.new(0, if touch then 0 else 0.5)
		holder.Position = if touch
			then UDim2.fromOffset(TouchLayout.Menu.Left, TouchLayout.Travel.Top)
			else UDim2.new(0, 16, 0.5, 0)
		for _, part in parts do
			part.Button.Root.Size = if touch
				then UDim2.fromOffset(TouchLayout.Travel.Width, TouchLayout.Travel.Height)
				else UDim2.fromOffset(WIDE, TALL)
			-- No toque só a moldura e o nome; na coluna, com a linha do que há lá.
			part.Art.AnchorPoint = Vector2.new(if touch then 0.5 else 0, if touch then 0 else 0.5)
			part.Art.Position = if touch then UDim2.new(0.5, 0, 0, 2) else UDim2.new(0, 5, 0.5, 0)
			part.Art.Size = if touch then UDim2.fromOffset(32, 21) else UDim2.fromOffset(ART, ART)
			part.Label.Position = if touch then UDim2.new(0, 2, 1, -14) else UDim2.fromOffset(ART + 12, 6)
			part.Label.Size = if touch then UDim2.new(1, -4, 0, 13) else UDim2.new(1, -(ART + 18), 0, 20)
			part.Label.TextXAlignment = if touch then Enum.TextXAlignment.Center else Enum.TextXAlignment.Left
			part.Detail.Visible = not touch
			part.Detail.Position = UDim2.fromOffset(ART + 12, 27)
			part.Detail.Size = UDim2.new(1, -(ART + 18), 0, 14)
			part.Detail.TextXAlignment = Enum.TextXAlignment.Left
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
	Watch.Observe(function(open)
		watching = open
		arrange()
	end)
	arrange()
	gui.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")
end

return TravelController
