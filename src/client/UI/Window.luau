--!strict
-- Peças de dentro das janelas (docs/HUD.md): o botão de uma ação, a lista rolável, o preço e a
-- confirmação em dois toques. A placa das janelas é a de UI/Plate.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Format = require(ReplicatedStorage.Shared.Util.Format)
local Kit = require(script.Parent.Kit)
local Theme = require(script.Parent.Theme)

local Colors = Theme.Colors

local CONFIRM_SECONDS = 3

local Window = {}

-- Altura de um botão de ação (duas linhas de texto), do cartão que o abriga e do cartão alto,
-- que tem uma nota embaixo.
Window.ActionHeight = 52
Window.RowHeight = 64
Window.TallRowHeight = 94

export type Action = {
	Root: TextButton,
	Face: Frame,
	Label: TextLabel,
	-- Desligado fica cinza, com o texto apagado; o motivo vai escrito nele.
	Paint: (text: string, color: Color3, enabled: boolean) -> (),
}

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

return Window
