--!strict
-- Peça única das janelas (docs/HUD.md): placa clara de contorno grosso, faixa de segurança
-- amarela e preta no topo, fechar de 44 px, linhas em cartões e um botão por ação.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Format = require(ReplicatedStorage.Shared.Util.Format)
local Icons = require(script.Parent.Icons)
local Kit = require(script.Parent.Kit)
local Modal = require(script.Parent.Modal)
local Theme = require(script.Parent.Theme)

local Colors = Theme.Colors

local STRIPE_HEIGHT = 8
local STRIPE_STEP = 24
-- Barras suficientes para a janela mais larga (660 px).
local STRIPE_BARS = 30
local CONFIRM_SECONDS = 3

local Window = {}

-- Onde o conteúdo começa, abaixo da faixa e do título.
Window.ContentTop = 62
-- Altura de um botão de ação (duas linhas de texto), do cartão que o abriga e do cartão alto,
-- que tem uma nota embaixo.
Window.ActionHeight = 52
Window.RowHeight = 64
Window.TallRowHeight = 94

export type Panel = { Root: Frame, Title: TextLabel, Close: TextButton }

export type Action = {
	Root: TextButton,
	Face: Frame,
	Label: TextLabel,
	-- Desligado fica cinza, com o texto apagado; o motivo vai escrito nele.
	Paint: (text: string, color: Color3, enabled: boolean) -> (),
}

export type ListSpec = {
	-- Nome do ScreenGui.
	Name: string,
	Title: string,
	Subtitle: string,
	Footer: string,
	-- Quanto dá para andar, a partir de onde a janela abriu, antes de ela fechar.
	CloseDistance: number,
}

export type ListPanel = {
	-- Abre (ou reaproveita) a janela, esvazia a lista e devolve onde pôr os cartões.
	Open: () -> ScrollingFrame,
	Close: () -> (),
}

local function block(parent: Instance, y: number, height: number, color: Color3): Frame
	local frame = Instance.new("Frame")
	frame.Position = UDim2.fromOffset(0, y)
	frame.Size = UDim2.new(1, 0, 0, height)
	frame.BackgroundColor3 = color
	frame.BorderSizePixel = 0
	frame.Parent = parent
	return frame
end

-- A assinatura das janelas. O CanvasGroup recorta as barras inclinadas e acompanha o canto.
local function stripe(parent: Frame)
	local group = Instance.new("CanvasGroup")
	group.Name = "Stripe"
	group.BackgroundTransparency = 1
	group.BorderSizePixel = 0
	group.Size = UDim2.new(1, 0, 0, 28)
	Kit.Corner(group, Theme.Radius.Large)

	block(group, 0, STRIPE_HEIGHT, Colors.Warning)
	for index = 0, STRIPE_BARS do
		local bar = Instance.new("Frame")
		bar.AnchorPoint = Vector2.new(0.5, 0.5)
		bar.Position = UDim2.fromOffset(index * STRIPE_STEP, STRIPE_HEIGHT / 2)
		bar.Size = UDim2.fromOffset(10, 30)
		bar.Rotation = 45
		bar.BackgroundColor3 = Colors.Line
		bar.BorderSizePixel = 0
		bar.Parent = group
	end
	-- Cobre o que sobra das barras embaixo da faixa.
	block(group, STRIPE_HEIGHT, 28 - STRIPE_HEIGHT, Colors.Surface).ZIndex = 2
	block(group, STRIPE_HEIGHT, Theme.Stroke.Thin, Colors.Line).ZIndex = 3
	group.Parent = parent
end

-- A janela, no centro de `parent`. Quem a usa liga o `Close`.
function Window.new(parent: Instance, name: string, title: string, size: UDim2, maxSize: Vector2?): Panel
	local root = Kit.Panel(parent, name, Colors.Surface, Theme.Radius.Large)
	root.AnchorPoint = Vector2.new(0.5, 0.5)
	root.Position = UDim2.fromScale(0.5, 0.5)
	root.Size = size
	root.Active = true
	-- Segura os toques: um Frame não barra o véu (só um botão barra); sem isto, tocar num espaço
	-- vazio da janela a fecharia.
	local catcher = Instance.new("TextButton")
	catcher.Name = "Catcher"
	catcher.AutoButtonColor = false
	catcher.Selectable = false
	catcher.Text = ""
	catcher.BackgroundTransparency = 1
	catcher.Size = UDim2.fromScale(1, 1)
	catcher.ZIndex = 0
	catcher.Parent = root
	if maxSize then
		local limit = Instance.new("UISizeConstraint")
		limit.MaxSize = maxSize
		limit.Parent = root
	end
	stripe(root)

	local heading = Kit.Label(root, "Title", title, Theme.TextSize.Title, Colors.Text)
	heading.Position = UDim2.fromOffset(16, 13)
	heading.Size = UDim2.new(1, -(Modal.CloseSize + 32), 0, Modal.CloseSize)
	heading.TextXAlignment = Enum.TextXAlignment.Left
	heading.TextTruncate = Enum.TextTruncate.AtEnd

	local close = Kit.Button(root, "Close", Colors.Danger, Theme.Radius.Small)
	close.Root.AnchorPoint = Vector2.new(1, 0)
	close.Root.Position = UDim2.new(1, -8, 0, 13)
	close.Root.Size = UDim2.fromOffset(Modal.CloseSize, Modal.CloseSize)
	local cross = Icons.new(close.Face, "Close", UDim2.fromOffset(24, 24))
	cross.AnchorPoint = Vector2.new(0.5, 0.5)
	cross.Position = UDim2.fromScale(0.5, 0.5)

	return { Root = root, Title = heading, Close = close.Root }
end

-- Texto de uma linha numa janela, alinhado à esquerda.
function Window.Text(parent: Instance, name: string, content: string, size: number, color: Color3): TextLabel
	local label = Kit.Label(parent, name, content, size, color)
	label.TextXAlignment = Enum.TextXAlignment.Left
	label.TextTruncate = Enum.TextTruncate.AtEnd
	return label
end

-- Lista rolável do `top` até `bottom` pixels antes do fim da janela.
function Window.List(parent: Instance, top: number, bottom: number): ScrollingFrame
	local list = Instance.new("ScrollingFrame")
	list.Name = "Rows"
	list.Position = UDim2.fromOffset(8, top)
	list.Size = UDim2.new(1, -16, 1, -(top + bottom))
	list.BackgroundTransparency = 1
	list.BorderSizePixel = 0
	list.CanvasSize = UDim2.fromOffset(0, 0)
	list.AutomaticCanvasSize = Enum.AutomaticSize.Y
	list.ScrollingDirection = Enum.ScrollingDirection.Y
	list.ScrollBarThickness = 6
	list.ScrollBarImageColor3 = Colors.TextMuted

	local layout = Instance.new("UIListLayout")
	layout.SortOrder = Enum.SortOrder.LayoutOrder
	layout.Padding = UDim.new(0, 8)
	layout.Parent = list
	-- Folga para o contorno dos cartões e para a barra de rolagem.
	local padding = Instance.new("UIPadding")
	padding.PaddingLeft = UDim.new(0, 4)
	padding.PaddingRight = UDim.new(0, 12)
	padding.PaddingTop = UDim.new(0, 4)
	padding.PaddingBottom = UDim.new(0, 4)
	padding.Parent = list
	list.Parent = parent
	return list
end

-- Cartão da lista; a faixa colorida diz de que tipo é a linha (raridade, zona, isca).
function Window.Card(parent: Instance, name: string, order: number, height: number, tag: Color3?): Frame
	local card = Instance.new("Frame")
	card.Name = name
	card.LayoutOrder = order
	card.Size = UDim2.new(1, 0, 0, height)
	card.BackgroundColor3 = Colors.Light
	card.BorderSizePixel = 0
	Kit.Corner(card, Theme.Radius.Small)
	Kit.Outline(card, Theme.Stroke.Thin)
	if tag then
		local bar = Kit.Panel(card, "Tag", tag, Theme.Radius.Round)
		bar.Position = UDim2.fromOffset(8, 8)
		bar.Size = UDim2.new(0, 8, 1, -16)
	end
	card.Parent = parent
	return card
end

-- Nome e detalhe à esquerda do cartão; `reserved` é a largura que os botões ocupam à direita.
function Window.Lines(card: Frame, title: string, detail: string, reserved: number): (TextLabel, TextLabel)
	local name = Window.Text(card, "Title", title, Theme.TextSize.Body, Colors.Text)
	name.Position = UDim2.fromOffset(24, 8)
	name.Size = UDim2.new(1, -(24 + reserved), 0, 20)

	local note = Window.Text(card, "Detail", detail, Theme.TextSize.Small, Colors.TextMuted)
	note.Position = UDim2.fromOffset(24, 29)
	note.Size = UDim2.new(1, -(24 + reserved), 0, 32)
	note.TextWrapped = true
	note.TextYAlignment = Enum.TextYAlignment.Top
	-- Duas linhas têm de continuar cabendo no cartão.
	note:SetAttribute("TextRoom", 2)
	return name, note
end

-- Linha no pé de um cartão alto, na largura toda; com `warn`, ganha o fundo amarelo de atenção.
function Window.Note(card: Frame, content: string, warn: boolean): TextLabel
	local note = Window.Text(card, "Note", content, Theme.TextSize.Small, Colors.TextMuted)
	note.Position = UDim2.new(0, 20, 1, -28)
	note.Size = UDim2.new(1, -28, 0, 20)
	note.TextScaled = true
	local fit = Instance.new("UITextSizeConstraint")
	fit.MaxTextSize = Theme.TextSize.Small
	fit.MinTextSize = Theme.TextSize.Tiny
	fit.Parent = note
	local padding = Instance.new("UIPadding")
	padding.PaddingLeft = UDim.new(0, 4)
	padding.PaddingRight = UDim.new(0, 4)
	padding.Parent = note
	if warn then
		note.BackgroundTransparency = 0
		note.BackgroundColor3 = Colors.Warning
		note.BorderSizePixel = 0
		note.TextColor3 = Colors.Text
		Kit.Corner(note, Theme.Radius.Small)
	end
	return note
end

-- Encosta o botão no canto de cima à direita de um cartão com nota embaixo.
function Window.AtTopRight(action: Action, offset: number, width: number)
	action.Root.AnchorPoint = Vector2.new(1, 0)
	action.Root.Position = UDim2.new(1, -offset, 0, 6)
	action.Root.Size = UDim2.fromOffset(width, Window.ActionHeight)
end

-- Botão de ação com texto. Posição e tamanho são do `Root`.
function Window.Action(parent: Instance, name: string, text: string, color: Color3): Action
	local button = Kit.Button(parent, name, color, Theme.Radius.Small)
	local label = Kit.Label(button.Face, "Label", text, Theme.TextSize.Small, Colors.Text)
	label.Position = UDim2.fromOffset(4, 0)
	label.Size = UDim2.new(1, -8, 1, 0)
	label.TextWrapped = true
	-- Preços compridos encolhem até o piso do celular, sem estourar o botão.
	label.TextScaled = true
	local fit = Instance.new("UITextSizeConstraint")
	fit.MaxTextSize = Theme.TextSize.Small
	fit.MinTextSize = Theme.TextSize.Tiny
	fit.Parent = label

	local function paint(content: string, shade: Color3, enabled: boolean)
		label.Text = content
		label.TextColor3 = if enabled then Colors.Text else Colors.TextMuted
		button.Face.BackgroundColor3 = if enabled then shade else Colors.SurfaceRaised
	end
	return { Root = button.Root, Face = button.Face, Label = label, Paint = paint }
end

-- Encosta o botão à direita do cartão, centrado na altura, a `offset` pixels da borda.
function Window.AtRight(action: Action, offset: number, width: number)
	action.Root.AnchorPoint = Vector2.new(1, 0.5)
	action.Root.Position = UDim2.new(1, -offset, 0.5, 0)
	action.Root.Size = UDim2.fromOffset(width, Window.ActionHeight)
end

-- Chama `render` agora e sempre que um destes atributos mudar. Só para janelas montadas uma vez.
function Window.Watch(instance: Instance, names: { string }, render: () -> ())
	for _, name in names do
		instance:GetAttributeChangedSignal(name):Connect(render)
	end
	render()
end

-- Atributo numérico, com um valor enquanto o servidor não o mandou.
function Window.Number(instance: Instance, name: string, default: number): number
	local value = instance:GetAttribute(name)
	return if type(value) == "number" then value else default
end

-- Texto de um botão de compra: com Gosma, o verbo e o preço; sem, o preço e quanto falta.
function Window.Price(verb: string, cost: number, gosma: number): (boolean, string)
	if gosma >= cost then
		return true, `{verb}\n{Format.Number(cost)}`
	end
	return false, `{Format.Number(cost)}\nFALTAM {Format.Number(math.ceil(cost - gosma))}`
end

-- Só executa no segundo toque, dado em até CONFIRM_SECONDS.
function Window.Confirmed(action: Action, run: () -> ())
	local armed = 0
	local text, color = "", Colors.Surface
	local function disarm()
		armed = 0
		action.Label.Text, action.Face.BackgroundColor3 = text, color
	end
	action.Root.Activated:Connect(function()
		if os.clock() < armed then
			disarm()
			run()
			return
		end
		if armed == 0 then
			text, color = action.Label.Text, action.Face.BackgroundColor3
		end
		local deadline = os.clock() + CONFIRM_SECONDS
		armed = deadline
		action.Label.Text, action.Face.BackgroundColor3 = "CONFIRMA?", Colors.Danger
		task.delay(CONFIRM_SECONDS, function()
			if armed == deadline and action.Root.Parent then
				disarm()
			end
		end)
	end)
end

-- Janela de lista aberta por um console do mundo: some quando o jogador se afasta.
function Window.ListPanel(spec: ListSpec): ListPanel
	local player = Players.LocalPlayer
	local modal = Modal.new(spec.Name, player:WaitForChild("PlayerGui"))
	local panel = Window.new(modal.Gui, "Window", spec.Title, UDim2.new(0, 460, 1, -8), Vector2.new(460, 420))
	panel.Close.Activated:Connect(modal.Close)

	local subtitle = Window.Text(panel.Root, "Subtitle", spec.Subtitle, Theme.TextSize.Small, Colors.Text)
	subtitle.Position = UDim2.fromOffset(16, Window.ContentTop)
	subtitle.Size = UDim2.new(1, -32, 0, 18)
	subtitle.TextScaled = true
	local fit = Instance.new("UITextSizeConstraint")
	fit.MaxTextSize = Theme.TextSize.Small
	fit.Parent = subtitle

	local list = Window.List(panel.Root, Window.ContentTop + 22, 30)

	local footer = Window.Text(panel.Root, "Footer", spec.Footer, Theme.TextSize.Tiny, Colors.TextMuted)
	footer.Position = UDim2.new(0, 16, 1, -26)
	footer.Size = UDim2.new(1, -32, 0, 18)

	local openedAt: Vector3? = nil
	local function rootPosition(): Vector3?
		local character = player.Character
		local root = character and character:FindFirstChild("HumanoidRootPart")
		return if root and root:IsA("BasePart") then root.Position else nil
	end

	-- Saiu de perto de onde abriu: a janela some.
	RunService.Heartbeat:Connect(function()
		if not modal.Gui.Enabled then
			return
		end
		local from, now = openedAt, rootPosition()
		if from and now and (now - from).Magnitude > spec.CloseDistance then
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
	}
end

return Window
