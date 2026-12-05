--!strict
-- Ícones da HUD montados com peças da interface (sem imagens enviadas à conta). Cada forma é
-- um retângulo de cantos redondos numa grade de 32 x 32; as formas com contorno ganham antes uma
-- cópia preta maior, e a união delas vira a silhueta.

local Theme = require(script.Parent.Theme)

local Colors = Theme.Colors

local GRID = 32
-- Quanto o contorno sobra de cada lado, em unidades da grade.
local OUTLINE = 2

type Shape = {
	X: number,
	Y: number,
	W: number,
	H: number,
	Color: Color3,
	-- Fração do lado menor: 0.5 é redondo.
	Round: number,
	Turn: number,
	Outlined: boolean,
}

-- Posição pelo centro.
local function body(
	x: number,
	y: number,
	w: number,
	h: number,
	color: Color3,
	round: number,
	turn: number?
): Shape
	return { X = x, Y = y, W = w, H = h, Color = color, Round = round, Turn = turn or 0, Outlined = true }
end

local function detail(
	x: number,
	y: number,
	w: number,
	h: number,
	color: Color3,
	round: number,
	turn: number?
): Shape
	return { X = x, Y = y, W = w, H = h, Color = color, Round = round, Turn = turn or 0, Outlined = false }
end

local ink = Colors.Line

-- Altura de cada faixa das formas fatiadas, em unidades da grade.
local SLICE = 1.2

-- Estrela de cinco pontas: nenhum retângulo faz a ponta, então ela é fatiada em faixas deitadas.
local function star(x: number, y: number, outer: number, inner: number, color: Color3): { Shape }
	local corners: { Vector2 } = {}
	for index = 0, 9 do
		local radius = if index % 2 == 0 then outer else inner
		local angle = index * math.pi / 5
		table.insert(corners, Vector2.new(x + math.sin(angle) * radius, y - math.cos(angle) * radius))
	end
	local shapes: { Shape } = {}
	for row = y - outer + SLICE / 2, y + outer * math.cos(math.pi / 5), SLICE do
		local crossings: { number } = {}
		for index, a in corners do
			local b = corners[index % #corners + 1]
			if (a.Y <= row) ~= (b.Y <= row) then
				table.insert(crossings, a.X + (row - a.Y) / (b.Y - a.Y) * (b.X - a.X))
			end
		end
		table.sort(crossings)
		for index = 1, #crossings - 1, 2 do
			local from, to = crossings[index], crossings[index + 1]
			table.insert(shapes, body((from + to) / 2, row, to - from, SLICE + 0.4, color, 0))
		end
	end
	return shapes
end

local SHAPES: { [string]: { Shape } } = {
	-- Gota de Gosma.
	Drop = {
		body(16, 11.9, 10, 10, Colors.Positive, 0.05, 45),
		body(16, 19, 20, 20, Colors.Positive, 0.5),
		detail(12, 19, 4, 6, Colors.Light, 0.5, 20),
	},
	-- Frasco do Laboratório.
	Flask = {
		body(16, 10, 8, 12, Colors.Surface, 0.1),
		body(16, 4.5, 13, 4, Colors.Surface, 0.5),
		body(16, 20.5, 21, 21, Colors.Surface, 0.5),
		detail(16, 22.5, 15, 13, Colors.Positive, 0.5),
		detail(13, 21, 3.5, 3.5, Colors.Light, 0.5),
	},
	-- Sacola da Loja.
	Bag = {
		body(11.5, 9, 3, 8, Colors.Surface, 0.4),
		body(20.5, 9, 3, 8, Colors.Surface, 0.4),
		body(16, 5.5, 12, 3, Colors.Surface, 0.4),
		body(16, 19.5, 23, 19, Colors.Surface, 0.2),
		detail(16, 20, 8, 8, Colors.Positive, 0.5),
	},
	-- Relógio do laboratório.
	Watch = {
		body(16, 5, 11, 8, Colors.SurfaceRaised, 0.2),
		body(16, 27, 11, 8, Colors.SurfaceRaised, 0.2),
		body(16, 16, 21, 19, Colors.Surface, 0.3),
		detail(16, 16, 14, 12, Colors.Accent, 0.25),
		detail(16, 16, 8, 2.5, ink, 0.5),
	},
	-- Livro do Catálogo.
	Book = {
		body(16, 16, 22, 26, Colors.Accent, 0.15),
		detail(9, 16, 3, 26, ink, 0),
		detail(19.5, 11, 11, 5, Colors.Surface, 0.3),
		detail(19.5, 19, 11, 2.5, ink, 0.5),
	},
	-- Mochila de Contenção.
	Backpack = {
		body(16, 6, 11, 6, Colors.SurfaceRaised, 0.4),
		body(16, 18.5, 21, 22, Colors.Accent, 0.35),
		detail(16, 13, 21, 2, ink, 0),
		detail(16, 22.5, 12, 9, Colors.Surface, 0.3),
	},
	-- Setas da troca de isca.
	Swap = {
		detail(15, 10, 19, 4.5, ink, 0.5),
		detail(22.5, 7, 10, 4.5, ink, 0.5, 45),
		detail(22.5, 13, 10, 4.5, ink, 0.5, -45),
		detail(17, 22, 19, 4.5, ink, 0.5),
		detail(9.5, 19, 10, 4.5, ink, 0.5, -45),
		detail(9.5, 25, 10, 4.5, ink, 0.5, 45),
	},
	-- Arpão com o carretel.
	Harpoon = {
		detail(16, 16, 25, 4.5, ink, 0.5, -45),
		detail(21, 7, 12, 4.5, ink, 0.5),
		detail(25, 11, 4.5, 12, ink, 0.5),
		body(8, 24, 9, 9, Colors.Surface, 0.5),
		detail(8, 24, 3, 3, ink, 0.5),
	},
	-- Aspirador: o bocal largo, o corpo e o cabo.
	Vacuum = {
		body(23, 9, 15, 15, Colors.Warning, 0.3, 45),
		body(14, 18, 13, 13, Colors.Surface, 0.4, 45),
		body(7, 25, 6, 10, Colors.SurfaceRaised, 0.3, 45),
		detail(24.5, 7.5, 6, 6, ink, 0.5),
	},
	-- Raio Trator: o emissor com o facho abrindo.
	Tractor = {
		body(9, 23, 13, 13, Colors.Surface, 0.5),
		body(16, 16, 5, 14, Colors.Positive, 0.5, 45),
		body(21, 11, 5, 21, Colors.Positive, 0.5, 45),
		body(26, 6, 4, 12, Colors.Positive, 0.5, 45),
		detail(9, 23, 5, 5, Colors.Positive, 0.5),
	},
	-- Camiseta da aparência.
	Shirt = {
		body(7.5, 11, 9, 8, Colors.Accent, 0.2, -35),
		body(24.5, 11, 9, 8, Colors.Accent, 0.2, 35),
		body(16, 18, 16, 21, Colors.Accent, 0.12),
		detail(16, 8.5, 7, 4, ink, 0.5),
	},
	-- Bastão Atordoante.
	Baton = {
		body(14, 18, 20, 6, Colors.Surface, 0.5, -45),
		body(8.5, 23.5, 10, 8, Colors.Warning, 0.3, -45),
		body(23, 9, 11, 11, Colors.Accent, 0.5),
		detail(21.5, 7.5, 3.5, 3.5, Colors.Light, 0.5),
	},
	-- Engrenagem das Configurações.
	Gear = {
		body(16, 16, 29, 6, Colors.Surface, 0.15),
		body(16, 16, 29, 6, Colors.Surface, 0.15, 45),
		body(16, 16, 29, 6, Colors.Surface, 0.15, 90),
		body(16, 16, 29, 6, Colors.Surface, 0.15, 135),
		body(16, 16, 18, 18, Colors.Surface, 0.5),
		detail(16, 16, 8, 8, ink, 0.5),
	},
	-- Radar guardado.
	Radar = {
		body(16, 16, 26, 26, Colors.Text, 0.5),
		detail(16, 10, 2.5, 12, Colors.Accent, 0.5),
		detail(21.5, 19, 6, 6, Colors.Positive, 0.5),
		detail(16, 16, 4, 4, Colors.Light, 0.5),
	},
	-- Casa: teleporte para a base.
	Home = {
		body(16, 10.5, 15, 15, Colors.Danger, 0.12, 45),
		body(16, 20.5, 20, 15, Colors.Light, 0.12),
		detail(16, 23.5, 6, 9, ink, 0.2),
	},
	-- Moeda: o mercador que compra.
	Coin = {
		body(16, 16, 27, 27, Colors.Warning, 0.5),
		detail(16, 16, 18, 18, ink, 0.5),
		detail(16, 16, 14, 14, Colors.Warning, 0.5),
		detail(16, 16, 4, 9, ink, 0.5),
		detail(10, 9.5, 5, 3, Colors.Light, 0.5, -40),
	},
	-- Cometa: a barraca das iscas.
	Comet = {
		body(9, 9, 15, 4, Colors.Light, 0.5, 45),
		body(7, 17, 12, 3.5, Colors.Light, 0.5, 45),
		body(17, 7, 12, 3.5, Colors.Light, 0.5, 45),
		body(20, 20, 18, 18, Colors.Accent, 0.5),
		detail(17, 17, 5, 5, Colors.Light, 0.5),
	},
	-- O fechar das janelas.
	Close = {
		body(16, 16, 28, 7, Colors.Light, 0.5, 45),
		body(16, 16, 28, 7, Colors.Light, 0.5, -45),
	},
	-- Menos e mais do volume.
	Minus = { body(16, 16, 24, 7, Colors.Light, 0.5) },
	Plus = {
		body(16, 16, 24, 7, Colors.Light, 0.5),
		body(16, 16, 7, 24, Colors.Light, 0.5),
	},
	-- Espécie já descoberta no Catálogo.
	Check = {
		body(10, 19.5, 14, 6, Colors.Light, 0.5, 45),
		body(19.5, 16, 24, 6, Colors.Light, 0.5, -45),
	},
	-- Seta que aponta o caminho (o dono gira o desenho).
	Arrow = {
		body(16, 18, 7, 22, Colors.Light, 0.4),
		body(12.1, 10.9, 18, 7, Colors.Light, 0.5, -45),
		body(19.9, 10.9, 18, 7, Colors.Light, 0.5, 45),
	},
	-- Estrela de quem ficou atordoado.
	Star = star(16, 17, 15, 7, Colors.Warning),
	-- Pular a abertura: duas pontas para a frente.
	Skip = {
		body(10.2, 13.2, 14, 6, Colors.Light, 0.5, 45),
		body(10.2, 18.8, 14, 6, Colors.Light, 0.5, -45),
		body(21.8, 13.2, 14, 6, Colors.Light, 0.5, 45),
		body(21.8, 18.8, 14, 6, Colors.Light, 0.5, -45),
	},
	-- Os lados do Cabo de guerra.
	Left = {
		body(15, 10.5, 18, 7, Colors.Surface, 0.5, -45),
		body(15, 21.5, 18, 7, Colors.Surface, 0.5, 45),
	},
	Right = {
		body(17, 10.5, 18, 7, Colors.Surface, 0.5, 45),
		body(17, 21.5, 18, 7, Colors.Surface, 0.5, -45),
	},
}

local Icons = {}

local function piece(parent: Instance, shape: Shape, grow: number, color: Color3, layer: number)
	local frame = Instance.new("Frame")
	frame.AnchorPoint = Vector2.new(0.5, 0.5)
	frame.Position = UDim2.fromScale(shape.X / GRID, shape.Y / GRID)
	frame.Size = UDim2.fromScale((shape.W + grow * 2) / GRID, (shape.H + grow * 2) / GRID)
	frame.Rotation = shape.Turn
	frame.BackgroundColor3 = color
	frame.BorderSizePixel = 0
	frame.ZIndex = layer
	if shape.Round > 0 then
		local corner = Instance.new("UICorner")
		corner.CornerRadius = UDim.new(shape.Round, 0)
		corner.Parent = frame
	end
	frame.Parent = parent
end

-- Um quadrado com o desenho, que acompanha o `size` pedido (sempre sem esticar). Com `tint`, o
-- que não é traço preto toma essa cor.
function Icons.new(parent: Instance, name: string, size: UDim2, tint: Color3?): Frame
	local holder = Instance.new("Frame")
	holder.Name = "Icon"
	holder.BackgroundTransparency = 1
	holder.Size = size
	local square = Instance.new("UIAspectRatioConstraint")
	square.Parent = holder

	local shapes = SHAPES[name]
	assert(shapes, `ícone desconhecido: {name}`)
	for _, shape in shapes do
		if shape.Outlined then
			piece(holder, shape, OUTLINE, ink, 1)
		end
	end
	for index, shape in shapes do
		local color = if tint and shape.Color ~= ink then tint else shape.Color
		piece(holder, shape, 0, color, index + 1)
	end
	holder.Parent = parent
	return holder
end

return Icons
