--!strict
-- Peças das janelas de lista (base cheia, Câmara de Mutação): cantos, textos, botões com
-- confirmação e a janela que fecha sozinha quando o jogador se afasta.

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")

local Modal = require(script.Parent.Modal)

local Widgets = {}

Widgets.Colors = table.freeze({
	Cyan = Color3.fromRGB(0, 229, 255),
	Yellow = Color3.fromRGB(255, 205, 40),
	Orange = Color3.fromRGB(255, 140, 0),
	Green = Color3.fromRGB(150, 255, 90),
	Red = Color3.fromRGB(255, 90, 90),
	Panel = Color3.fromRGB(20, 24, 36),
	Card = Color3.fromRGB(34, 40, 58),
	Muted = Color3.fromRGB(180, 190, 210),
	Disabled = Color3.fromRGB(110, 116, 132),
})

local Colors = Widgets.Colors
local CONFIRM_SECONDS = 3

export type PanelSpec = {
	-- Nome do ScreenGui.
	Name: string,
	Title: string,
	TitleColor: Color3,
	Subtitle: string,
	Footer: string,
	-- Quanto dá para andar, a partir de onde a janela abriu, antes de ela fechar.
	CloseDistance: number,
}

export type ListPanel = {
	-- Abre (ou reaproveita) a janela, esvazia a lista e devolve onde pôr as linhas.
	Open: () -> ScrollingFrame,
	Close: () -> (),
}

function Widgets.Round(parent: Instance, radius: number)
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, radius)
	corner.Parent = parent
end

function Widgets.Label(parent: Instance, content: string, size: number, color: Color3): TextLabel
	local new = Instance.new("TextLabel")
	new.BackgroundTransparency = 1
	new.Font = Enum.Font.FredokaOne
	new.TextSize = size
	new.TextColor3 = color
	new.TextXAlignment = Enum.TextXAlignment.Left
	new.TextTruncate = Enum.TextTruncate.AtEnd
	new.Text = content
	new.Parent = parent
	return new
end

-- Texto que encolhe para caber numa linha estreita.
function Widgets.FitLabel(parent: Instance, content: string, size: number, color: Color3): TextLabel
	local new = Widgets.Label(parent, content, size, color)
	new.TextScaled = true
	local limit = Instance.new("UITextSizeConstraint")
	limit.MaxTextSize = size
	limit.Parent = new
	return new
end

function Widgets.Button(parent: Instance, name: string, content: string, color: Color3): TextButton
	local new = Instance.new("TextButton")
	new.Name = name
	new.BackgroundColor3 = color
	new.Font = Enum.Font.FredokaOne
	new.TextSize = 14
	new.TextColor3 = Colors.Panel
	new.Text = content
	new.Parent = parent
	Widgets.Round(new, 8)
	return new
end

-- O "X" no canto de cima das janelas, no tamanho mínimo para o dedo.
function Widgets.CloseButton(parent: Instance): TextButton
	local new = Widgets.Button(parent, "Close", "X", Colors.Red)
	new.AnchorPoint = Vector2.new(1, 0)
	new.Position = UDim2.new(1, -6, 0, 6)
	new.Size = UDim2.fromOffset(Modal.CloseSize, Modal.CloseSize)
	new.TextSize = 20
	new.TextColor3 = Color3.new(1, 1, 1)
	return new
end

-- Só executa no segundo toque, dado em até CONFIRM_SECONDS.
function Widgets.Confirmed(control: TextButton, action: () -> ())
	local armed = 0
	local text, color = control.Text, control.BackgroundColor3
	control.Activated:Connect(function()
		if os.clock() < armed then
			armed = 0
			control.Text, control.BackgroundColor3 = text, color
			action()
			return
		end
		local until_ = os.clock() + CONFIRM_SECONDS
		armed = until_
		control.Text, control.BackgroundColor3 = "CONFIRMA?", Colors.Red
		task.delay(CONFIRM_SECONDS, function()
			if armed == until_ and control.Parent then
				control.Text, control.BackgroundColor3 = text, color
			end
		end)
	end)
end

-- Linha da lista, com uma faixa colorida à esquerda.
function Widgets.Card(parent: Instance, name: string, order: number, height: number, stripe: Color3): Frame
	local card = Instance.new("Frame")
	card.Name = name
	card.LayoutOrder = order
	card.Size = UDim2.new(1, 0, 0, height)
	card.BackgroundColor3 = Colors.Card
	card.BorderSizePixel = 0
	card.Parent = parent
	Widgets.Round(card, 10)

	local bar = Instance.new("Frame")
	bar.Size = UDim2.new(0, 6, 1, -16)
	bar.Position = UDim2.fromOffset(8, 8)
	bar.BackgroundColor3 = stripe
	bar.BorderSizePixel = 0
	bar.Parent = card
	Widgets.Round(bar, 3)
	return card
end

function Widgets.ListPanel(spec: PanelSpec): ListPanel
	local player = Players.LocalPlayer
	local gui = Instance.new("ScreenGui")
	gui.Name = spec.Name
	gui.ResetOnSpawn = false
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	gui.DisplayOrder = 5
	gui.Parent = player:WaitForChild("PlayerGui")

	local window: Frame? = nil
	local list: ScrollingFrame? = nil
	local openedAt: Vector3? = nil

	local function rootPosition(): Vector3?
		local character = player.Character
		local root = character and character:FindFirstChild("HumanoidRootPart")
		return if root and root:IsA("BasePart") then root.Position else nil
	end

	local function close()
		if window then
			window:Destroy()
		end
		window, list, openedAt = nil, nil, nil
	end

	local function build(): ScrollingFrame
		local new = Instance.new("Frame")
		new.Name = "Window"
		new.AnchorPoint = Vector2.new(0.5, 0.5)
		new.Position = UDim2.fromScale(0.5, 0.5)
		new.Size = UDim2.new(0, 440, 0.94, 0)
		new.BackgroundColor3 = Colors.Panel
		new.Active = true
		new.Parent = gui
		Widgets.Round(new, 14)
		local limit = Instance.new("UISizeConstraint")
		limit.MaxSize = Vector2.new(440, 380)
		limit.Parent = new
		local stroke = Instance.new("UIStroke")
		stroke.Color = spec.TitleColor
		stroke.Thickness = 2
		stroke.Parent = new

		local title = Widgets.Label(new, spec.Title, 20, spec.TitleColor)
		title.Position = UDim2.fromOffset(14, 8)
		title.Size = UDim2.new(1, -60, 0, 24)
		local subtitle = Widgets.FitLabel(new, spec.Subtitle, 13, Color3.new(1, 1, 1))
		subtitle.Position = UDim2.fromOffset(14, 32)
		subtitle.Size = UDim2.new(1, -70, 0, 18)

		Widgets.CloseButton(new).Activated:Connect(close)

		local rows = Instance.new("ScrollingFrame")
		rows.Name = "Rows"
		rows.Position = UDim2.fromOffset(10, 56)
		rows.Size = UDim2.new(1, -20, 1, -86)
		rows.BackgroundTransparency = 1
		rows.BorderSizePixel = 0
		rows.CanvasSize = UDim2.fromOffset(0, 0)
		rows.AutomaticCanvasSize = Enum.AutomaticSize.Y
		rows.ScrollingDirection = Enum.ScrollingDirection.Y
		rows.ScrollBarThickness = 5
		rows.Parent = new

		local footer = Widgets.FitLabel(new, spec.Footer, 12, Colors.Cyan)
		footer.Position = UDim2.new(0, 14, 1, -26)
		footer.Size = UDim2.new(1, -28, 0, 20)

		window, list, openedAt = new, rows, rootPosition()
		return rows
	end

	-- Saiu de perto de onde abriu: a janela some.
	RunService.Heartbeat:Connect(function()
		local from, now = openedAt, rootPosition()
		if from and now and (now - from).Magnitude > spec.CloseDistance then
			close()
		end
	end)

	return {
		Open = function()
			local rows = list or build()
			rows:ClearAllChildren()
			local layout = Instance.new("UIListLayout")
			layout.SortOrder = Enum.SortOrder.LayoutOrder
			layout.Padding = UDim.new(0, 6)
			layout.Parent = rows
			return rows
		end,
		Close = close,
	}
end

return Widgets
