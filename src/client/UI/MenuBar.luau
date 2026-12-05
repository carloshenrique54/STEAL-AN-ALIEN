--!strict
-- Botões de menu do toque (LAB, LOJA, CATÁLOGO) numa linha no alto à esquerda: ícone em cima,
-- nome embaixo. Cada controller põe o seu. No teclado não aparecem (há os atalhos) e somem
-- durante o puxão.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local TouchLayout = require(ReplicatedStorage.Shared.Logic.TouchLayout)
local InputMode = require(script.Parent.Parent.State.InputMode)
local PullState = require(script.Parent.Parent.State.PullState)
local Icons = require(script.Parent.Icons)
local Kit = require(script.Parent.Kit)
local Theme = require(script.Parent.Theme)

export type Item = {
	Name: string,
	-- Chave em TouchLayout.Menu.Widths, e a ordem na linha.
	Id: string,
	Order: number,
	Label: string,
	Color: Color3,
	Icon: string,
	Activated: () -> (),
}

local MenuBar = {}

local row: Frame? = nil

local function build(): Frame
	local gui = Instance.new("ScreenGui")
	gui.Name = "MenuBar"
	gui.ResetOnSpawn = false
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling

	local frame = Instance.new("Frame")
	frame.Name = "Row"
	frame.BackgroundTransparency = 1
	frame.Position = UDim2.fromOffset(TouchLayout.Menu.Left, TouchLayout.Menu.Top)
	frame.Size = UDim2.fromOffset(0, TouchLayout.Menu.Height)
	frame.AutomaticSize = Enum.AutomaticSize.X
	local list = Instance.new("UIListLayout")
	list.FillDirection = Enum.FillDirection.Horizontal
	list.SortOrder = Enum.SortOrder.LayoutOrder
	list.Padding = UDim.new(0, TouchLayout.Menu.Gap)
	list.Parent = frame
	frame.Parent = gui

	local touch, pulling = false, false
	local function refresh()
		frame.Visible = touch and not pulling
	end
	InputMode.Observe(function(value)
		touch = value
		refresh()
	end)
	PullState.Observe(function(value)
		pulling = value
		refresh()
	end)
	gui.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")
	return frame
end

function MenuBar.Add(item: Item)
	local parent = row or build()
	row = parent
	local button = Kit.Button(parent, item.Name, item.Color, Theme.Radius.Large)
	button.Root.LayoutOrder = item.Order
	button.Root.Size = UDim2.fromOffset((TouchLayout.Menu.Widths :: any)[item.Id], TouchLayout.Menu.Height)

	local icon = Icons.new(button.Face, item.Icon, UDim2.fromOffset(28, 28))
	icon.AnchorPoint = Vector2.new(0.5, 0)
	icon.Position = UDim2.new(0.5, 0, 0, 2)
	local label = Kit.Label(button.Face, "Label", item.Label, Theme.TextSize.Tiny, Theme.Colors.Text)
	label.AnchorPoint = Vector2.new(0.5, 1)
	label.Position = UDim2.new(0.5, 0, 1, -1)
	label.Size = UDim2.new(1, 0, 0, 14)
	-- O botão tem a largura contada: com a folga inteira, CATÁLOGO encosta nas bordas.
	label:SetAttribute("TextRoom", 2)

	button.Root.Activated:Connect(item.Activated)
end

return MenuBar
