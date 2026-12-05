--!strict
-- Mochila de Contenção: uma placa abaixo da Gosma com um espaço por vaga, que enche conforme os
-- aliens entram e fica vermelha quando lota. Lida dos atributos que o servidor replica.

local Players = game:GetService("Players")

local Icons = require(script.Parent.Parent.UI.Icons)
local Kit = require(script.Parent.Parent.UI.Kit)
local Theme = require(script.Parent.Parent.UI.Theme)

local Colors = Theme.Colors
local SLOT = 14

local BackpackHudController = {}

local function slot(parent: Instance, order: number, filled: boolean)
	local circle = Kit.Panel(
		parent,
		`Slot{order}`,
		if filled then Colors.Positive else Colors.SurfaceRaised,
		Theme.Radius.Round
	)
	circle.LayoutOrder = order
	circle.Size = UDim2.fromOffset(SLOT, SLOT)
	if filled then
		-- O miolo escuro distingue cheio de vazio mesmo sem a cor.
		local core = Instance.new("Frame")
		core.AnchorPoint = Vector2.new(0.5, 0.5)
		core.Position = UDim2.fromScale(0.5, 0.5)
		core.Size = UDim2.fromOffset(6, 6)
		core.BackgroundColor3 = Colors.Line
		core.BorderSizePixel = 0
		Kit.Corner(core, Theme.Radius.Round)
		core.Parent = circle
	end
end

function BackpackHudController:Start()
	local player = Players.LocalPlayer

	local gui = Instance.new("ScreenGui")
	gui.Name = "BackpackHud"
	gui.ResetOnSpawn = false
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling

	local panel = Kit.Panel(gui, "Backpack", Colors.Surface, Theme.Radius.Round)
	panel.AnchorPoint = Vector2.new(1, 0)
	panel.Position = UDim2.new(1, -19, 0, 67)
	panel.Size = UDim2.fromOffset(0, 30)
	panel.AutomaticSize = Enum.AutomaticSize.X
	local padding = Instance.new("UIPadding")
	padding.PaddingLeft = UDim.new(0, 8)
	padding.PaddingRight = UDim.new(0, 8)
	padding.Parent = panel
	local list = Instance.new("UIListLayout")
	list.FillDirection = Enum.FillDirection.Horizontal
	list.VerticalAlignment = Enum.VerticalAlignment.Center
	list.SortOrder = Enum.SortOrder.LayoutOrder
	list.Padding = UDim.new(0, 4)
	list.Parent = panel
	Icons.new(panel, "Backpack", UDim2.fromOffset(24, 24))

	local function draw()
		local count = player:GetAttribute("BackpackCount") or 0
		local capacity = player:GetAttribute("BackpackCapacity") or 0
		for _, child in panel:GetChildren() do
			if child:IsA("Frame") and child.Name ~= "Icon" then
				child:Destroy()
			end
		end
		for index = 1, capacity do
			slot(panel, index, index <= count)
		end
		panel.Visible = capacity > 0
		panel.BackgroundColor3 = if capacity > 0 and count >= capacity then Colors.Danger else Colors.Surface
	end
	player:GetAttributeChangedSignal("BackpackCount"):Connect(draw)
	player:GetAttributeChangedSignal("BackpackCapacity"):Connect(draw)
	draw()

	gui.Parent = player:WaitForChild("PlayerGui")
end

return BackpackHudController
