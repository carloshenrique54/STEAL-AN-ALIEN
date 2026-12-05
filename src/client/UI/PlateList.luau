--!strict
-- Janela de lista no desenho da carta, aberta por um console do mundo (mercadores, mutação, base
-- cheia): a lista rolável, os cartões com a figura à esquerda e o fechar sozinho quando o jogador
-- se afasta de onde abriu.

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")

local Kit = require(script.Parent.Kit)
local Modal = require(script.Parent.Modal)
local Plate = require(script.Parent.Plate)
local Theme = require(script.Parent.Theme)
local Window = require(script.Parent.Window)

local Colors = Theme.Colors

local ART = 72

local PlateList = {}

-- Onde os textos começam, à direita da figura.
PlateList.TextX = ART + 16
PlateList.RowHeight = ART + 16

export type Spec = {
	-- Nome do ScreenGui.
	Name: string,
	Title: string,
	Icon: string,
	Accent: Color3,
	-- A fala do BIP no pé.
	Tip: string,
	-- Quanto dá para andar, a partir de onde a janela abriu, antes de ela fechar.
	CloseDistance: number,
}

export type PlateList = {
	-- Abre (ou reaproveita) a janela, esvazia a lista e devolve onde pôr os cartões.
	Open: () -> ScrollingFrame,
	Close: () -> (),
	IsOpen: () -> boolean,
	Say: (text: string) -> (),
}

local function rootPosition(): Vector3?
	local character = Players.LocalPlayer.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	return if root and root:IsA("BasePart") then root.Position else nil
end

function PlateList.Card(list: Instance, name: string, order: number, height: number?): Frame
	local row = Instance.new("Frame")
	row.Name = name
	row.LayoutOrder = order
	row.Size = UDim2.new(1, 0, 0, height or PlateList.RowHeight)
	Plate.Paint(row, Plate.Sheet, 12, nil, Theme.Stroke.Thin)
	row.Parent = list
	return row
end

-- A moldura da figura, no canto de cima à esquerda do cartão.
function PlateList.Picture(row: Frame, color: Color3): Frame
	local art = Plate.Art(row, "Art", color:Lerp(Plate.Background, 0.5), 10)
	art.Position = UDim2.fromOffset(8, 8)
	art.Size = UDim2.fromOffset(ART, ART)
	return art
end

-- Uma linha de texto à direita da figura; `reserved` é a largura dos botões.
function PlateList.Words(
	row: Frame,
	name: string,
	content: string,
	y: number,
	size: number,
	tint: Color3,
	reserved: number
): TextLabel
	local label = Plate.Words(row, name, content, size, tint)
	label.Position = UDim2.fromOffset(PlateList.TextX, y)
	label.Size = UDim2.new(1, -(PlateList.TextX + reserved), 0, size + 4)
	label.TextXAlignment = Enum.TextXAlignment.Left
	return label
end

-- Linha no pé de um cartão mais alto, na largura toda; com `warn`, no fundo amarelo de atenção.
function PlateList.Note(row: Frame, content: string, warn: boolean)
	local note =
		Plate.Words(row, "Note", content, Theme.TextSize.Small, if warn then Colors.Text else Plate.Soft)
	note.Position = UDim2.new(0, 8, 1, -30)
	note.Size = UDim2.new(1, -16, 0, 22)
	if warn then
		note.BackgroundTransparency = 0
		note.BackgroundColor3 = Colors.Warning
		note.BorderSizePixel = 0
		Kit.Corner(note, Theme.Radius.Small)
	end
end

-- Cartão só de texto, para a lista vazia ou um recado no alto dela.
function PlateList.Message(list: Instance, title: string, detail: string, order: number?)
	local row = PlateList.Card(list, "Message", order or 0)
	local head = Plate.Words(row, "Title", title, Theme.TextSize.Body, Colors.Light)
	head.Position = UDim2.fromOffset(12, 14)
	head.Size = UDim2.new(1, -24, 0, 22)
	local note = Plate.Words(row, "Detail", detail, Theme.TextSize.Small, Plate.Soft)
	note.Position = UDim2.fromOffset(12, 40)
	note.Size = UDim2.new(1, -24, 0, 36)
end

function PlateList.new(spec: Spec): PlateList
	local modal = Modal.new(spec.Name, Players.LocalPlayer:WaitForChild("PlayerGui"))
	local panel = Plate.Window(modal.Gui, {
		Name = "Window",
		Title = spec.Title,
		Icon = spec.Icon,
		Size = UDim2.new(1, -16, 1, -8),
		MaxSize = Vector2.new(520, 420),
		Accent = spec.Accent,
		Tip = true,
	})
	panel.Close.Activated:Connect(modal.Close)
	panel.Say(spec.Tip)

	local list = Window.List(panel.Body, 0, 0)
	list.Position = UDim2.fromOffset(0, 0)
	list.Size = UDim2.fromScale(1, 1)
	list.ScrollBarImageColor3 = Plate.Soft

	local openedAt: Vector3? = nil
	-- Saiu de perto de onde abriu: a janela some.
	RunService.Heartbeat:Connect(function()
		local from, now = openedAt, rootPosition()
		if modal.Gui.Enabled and from and now and (now - from).Magnitude > spec.CloseDistance then
			modal.Close()
		end
	end)

	return {
		Open = function()
			for _, child in list:GetChildren() do
				if child:IsA("GuiObject") then
					child:Destroy()
				end
			end
			if not modal.Gui.Enabled then
				openedAt = rootPosition()
				modal.Open()
			end
			return list
		end,
		Close = modal.Close,
		IsOpen = function()
			return modal.Gui.Enabled
		end,
		Say = panel.Say,
	}
end

return PlateList
