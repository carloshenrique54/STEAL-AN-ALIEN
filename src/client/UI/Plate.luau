--!strict
-- Peças do desenho de colecionável (a carta, aprovada pelo usuário): placa azul-escura, ficha,
-- moldura na cor da coisa com um traço claro por dentro, textos que encolhem para caber, a dica do
-- BIP e a janela. A carta, o relógio, o Laboratório, a Aparência e a LOJA são montados com elas.

local TweenService = game:GetService("TweenService")

local Accessibility = require(script.Parent.Parent.State.Accessibility)
local BipFace = require(script.Parent.BipFace)
local Icons = require(script.Parent.Icons)
local Kit = require(script.Parent.Kit)
local Theme = require(script.Parent.Theme)

local Colors = Theme.Colors

-- Aba do nome, fechar (o mínimo para o dedo), dica do pé e a carinha do BIP nela.
local HEADER = 48
local CLOSE = 44
local TIP = 44
local FACE = 30

local Plate = {}

Plate.Background = Color3.fromRGB(30, 33, 62)
Plate.Sheet = Color3.fromRGB(56, 58, 82)
Plate.Slot = Color3.fromRGB(38, 40, 62)
Plate.Soft = Color3.fromRGB(214, 220, 238)
Plate.Faint = Color3.fromRGB(128, 136, 168)

-- Quadro vazio, em pixels.
function Plate.Box(parent: Instance, name: string, x: number, y: number, width: number, height: number): Frame
	local frame = Instance.new("Frame")
	frame.Name = name
	frame.BackgroundTransparency = 1
	frame.BorderSizePixel = 0
	frame.Position = UDim2.fromOffset(x, y)
	frame.Size = UDim2.fromOffset(width, height)
	frame.Parent = parent
	return frame
end

-- Pinta um quadro como placa: fundo, canto e contorno (preto, ou da cor `edge`).
function Plate.Paint(
	frame: GuiObject,
	color: Color3,
	radius: number,
	edge: Color3?,
	thickness: number?
): UIStroke
	frame.BackgroundTransparency = 0
	frame.BackgroundColor3 = color
	frame.BorderSizePixel = 0
	Kit.Corner(frame, UDim.new(0, radius))
	local stroke = Kit.Outline(frame, thickness or Theme.Stroke.Thick)
	if edge then
		stroke.Color = edge
	end
	return stroke
end

-- Faixa de alarme no desenho da carta: o fundo escurecido na cor do aviso e o contorno nela. A
-- função devolvida troca a cor. Posição e tamanho ficam com quem chama.
function Plate.Alarm(parent: Instance, name: string, color: Color3): (Frame, (color: Color3) -> ())
	local frame = Instance.new("Frame")
	frame.Name = name
	local stroke = Plate.Paint(frame, Plate.Background, 14)
	local function tint(shade: Color3)
		frame.BackgroundColor3 = shade:Lerp(Plate.Background, 0.55)
		stroke.Color = shade
	end
	tint(color)
	frame.Parent = parent
	return frame, tint
end

-- Enfeite sem contorno (bolinha, losango ou barra), centrado em (x, y).
function Plate.Shape(
	parent: Instance,
	x: number,
	y: number,
	width: number,
	height: number,
	color: Color3,
	transparency: number,
	round: number,
	turn: number?
): Frame
	local frame = Instance.new("Frame")
	frame.AnchorPoint = Vector2.new(0.5, 0.5)
	frame.Position = UDim2.fromOffset(x, y)
	frame.Size = UDim2.fromOffset(width, height)
	frame.BackgroundColor3 = color
	frame.BackgroundTransparency = transparency
	frame.BorderSizePixel = 0
	frame.Rotation = turn or 0
	if round > 0 then
		Kit.Corner(frame, UDim.new(round, 0))
	end
	frame.Parent = parent
	return frame
end

-- A moldura colorida do desenho. Posição e tamanho ficam com quem chama.
function Plate.Art(parent: Instance, name: string, color: Color3, radius: number): Frame
	local frame = Instance.new("Frame")
	frame.Name = name
	Plate.Paint(frame, color, radius)
	-- Um segundo traço claro por dentro dá o brilho da moldura.
	local glow = Plate.Box(frame, "Glow", 3, 3, 0, 0)
	glow.Size = UDim2.new(1, -6, 1, -6)
	Kit.Corner(glow, UDim.new(0, math.max(radius - 3, 0)))
	local stroke = Kit.Outline(glow, Theme.Stroke.Thin)
	stroke.Color = color:Lerp(Colors.Light, 0.6)
	frame.Parent = parent
	return frame
end

-- Troca a cor de uma moldura feita por `Plate.Art`.
function Plate.Tint(art: Frame, color: Color3)
	art.BackgroundColor3 = color
	local glow = art:FindFirstChild("Glow")
	local stroke = glow and glow:FindFirstChildOfClass("UIStroke")
	if stroke then
		stroke.Color = color:Lerp(Colors.Light, 0.6)
	end
end

-- Texto que encolhe para caber, até o piso do celular.
function Plate.Words(parent: Instance, name: string, content: string, size: number, color: Color3): TextLabel
	local label = Kit.Label(parent, name, content, size, color)
	label.TextWrapped = true
	label.TextScaled = true
	local fit = Instance.new("UITextSizeConstraint")
	fit.MaxTextSize = size
	fit.MinTextSize = Theme.TextSize.Tiny
	fit.Parent = label
	return label
end

-- O pulo de uma figura quando a compra é confirmada.
function Plate.Pop(target: GuiObject)
	if Accessibility.ReducedMotion() then
		return
	end
	local scale = Instance.new("UIScale")
	scale.Scale = 1.25
	scale.Parent = target
	local settle = TweenService:Create(scale, TweenInfo.new(0.35, Enum.EasingStyle.Back), { Scale = 1 })
	settle:Play()
	settle.Completed:Connect(function()
		scale:Destroy()
	end)
end

-- Faixas inclinadas e luzes atrás de tudo. O CanvasGroup recorta no canto da placa.
function Plate.Backdrop(parent: GuiObject, color: Color3): GuiObject
	local group = Instance.new("CanvasGroup")
	group.Name = "Backdrop"
	group.BackgroundTransparency = 1
	group.Size = UDim2.fromScale(1, 1)
	Kit.Corner(group, Theme.Radius.Large)
	Plate.Shape(group, 395, 30, 26, 200, color, 0.88, 0, 40)
	Plate.Shape(group, 440, 30, 14, 200, color, 0.92, 0, 40)
	Plate.Shape(group, 150, 380, 40, 220, color, 0.93, 0, 40)
	Plate.Shape(group, 320, 30, 46, 24, Colors.Line, 0.6, 0.5)
	Plate.Shape(group, 362, 18, 8, 8, color, 0.5, 0.5)
	Plate.Shape(group, 500, 44, 12, 12, Plate.Soft, 0.85, 0.5)
	Plate.Shape(group, 520, 22, 7, 7, Plate.Soft, 0.8, 0.5)
	group.Parent = parent
	return group
end

-- A dica amarela do pé, com a carinha do BIP. Devolve o texto dela; `height` é a da placa.
function Plate.Tip(parent: Instance, height: number): TextLabel
	local footer = Kit.Panel(parent, "Footer", Colors.Warning, Theme.Radius.Small)
	footer.AnchorPoint = Vector2.new(0, 1)
	footer.Position = UDim2.new(0, 14, 1, -10)
	footer.Size = UDim2.new(1, -28, 0, height)
	local face = BipFace.new(footer)
	face.AnchorPoint = Vector2.new(0, 1)
	face.Position = UDim2.new(0, 8, 1, 0)
	face.Size = UDim2.fromOffset(FACE, FACE + BipFace.Extra)
	local line = Kit.Label(footer, "Line", "", Theme.TextSize.Small, Colors.Text)
	line.Position = UDim2.fromOffset(FACE + 18, 2)
	line.Size = UDim2.new(1, -(FACE + 26), 1, -4)
	line.TextWrapped = true
	line.TextXAlignment = Enum.TextXAlignment.Left
	return line
end

export type Window = {
	Root: Frame,
	Close: TextButton,
	-- A aba do nome, para quem precisa pôr algo ao lado dela.
	Header: Frame,
	-- A área abaixo do nome (e acima da dica, quando há).
	Body: Frame,
	-- Troca a fala do BIP; sem dica, não faz nada.
	Say: (text: string) -> (),
}

export type WindowSpec = {
	Name: string,
	Title: string,
	Icon: string,
	Size: UDim2,
	MaxSize: Vector2,
	Accent: Color3,
	-- Largura da aba do nome; sem ela, vai até perto do fechar.
	HeaderWidth: number?,
	-- Com a dica do BIP no pé.
	Tip: boolean,
}

-- Janela no desenho da carta, no meio de `parent`; quem a usa liga o `Close`.
function Plate.Window(parent: Instance, spec: WindowSpec): Window
	local root = Kit.Panel(parent, spec.Name, Plate.Background, Theme.Radius.Large)
	root.AnchorPoint = Vector2.new(0.5, 0.5)
	root.Position = UDim2.fromScale(0.5, 0.5)
	root.Size = spec.Size
	root.Active = true
	local limit = Instance.new("UISizeConstraint")
	limit.MaxSize = spec.MaxSize
	limit.Parent = root
	-- Segura os toques (o véu a fecharia).
	local catcher = Instance.new("TextButton")
	catcher.Name = "Catcher"
	catcher.AutoButtonColor = false
	catcher.Selectable = false
	catcher.Text = ""
	catcher.BackgroundTransparency = 1
	catcher.Size = UDim2.fromScale(1, 1)
	catcher.ZIndex = 0
	catcher.Parent = root
	Plate.Backdrop(root, spec.Accent).ZIndex = 0

	local header = Plate.Box(root, "Header", 10, 8, 0, HEADER)
	header.Size = if spec.HeaderWidth
		then UDim2.fromOffset(spec.HeaderWidth, HEADER)
		else UDim2.new(1, -(CLOSE + 28), 0, HEADER)
	Plate.Paint(header, Plate.Slot, 14, spec.Accent)
	local icon = Icons.new(header, spec.Icon, UDim2.fromOffset(28, 28))
	icon.Position = UDim2.fromOffset(9, (HEADER - 28) / 2)
	local title = Plate.Words(header, "Title", spec.Title, 26, Colors.Light)
	title.Position = UDim2.fromOffset(44, 6)
	title.Size = UDim2.new(1, -52, 1, -12)
	title.TextXAlignment = Enum.TextXAlignment.Left
	Kit.Inked(title)

	local close = Kit.Button(root, "Close", Colors.Danger, Theme.Radius.Small)
	close.Root.AnchorPoint = Vector2.new(1, 0)
	close.Root.Position = UDim2.new(1, -8, 0, 10)
	close.Root.Size = UDim2.fromOffset(CLOSE, CLOSE)
	local cross = Icons.new(close.Face, "Close", UDim2.fromOffset(24, 24))
	cross.AnchorPoint = Vector2.new(0.5, 0.5)
	cross.Position = UDim2.fromScale(0.5, 0.5)

	local top = HEADER + 16
	local bottom = if spec.Tip then TIP + 18 else 10
	local body = Plate.Box(root, "Body", 12, top, 0, 0)
	body.Size = UDim2.new(1, -24, 1, -(top + bottom))
	local line = if spec.Tip then Plate.Tip(root, TIP) else nil

	return {
		Root = root,
		Close = close.Root,
		Header = header,
		Body = body,
		Say = function(text: string)
			if line then
				line.Text = text
			end
		end,
	}
end

return Plate
