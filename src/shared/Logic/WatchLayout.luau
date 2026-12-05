--!strict
-- O relógio do laboratório, como lista de peças presas na ponta do antebraço esquerdo (um conjunto
-- por modelo de Config/Loadout.Watches), e a conta de enquadramento de quem olha para ele. Puro,
-- testado no Lune.

export type Vec = { number }

-- Main é a cor escolhida pelo jogador e Glow o brilho dela; as outras são fixas.
export type Role = "Main" | "Glow" | "Ink" | "Shell" | "Warn"

export type Piece = {
	Name: string,
	Size: Vec,
	-- Em relação ao centro do antebraço (-X é o lado de fora do braço esquerdo, -Y a mão).
	Offset: Vec,
	Role: Role,
	-- Disco deitado no braço (cilindro com o eixo em X) ou bola, quando os três lados são iguais.
	Shape: ("Disc" | "Ball")?,
}

local WatchLayout = {
	-- Nome da peça de onde sai o holograma.
	ScreenName = "Screen",
}

local function piece(name: string, role: Role, size: Vec, offset: Vec, shape: ("Disc" | "Ball")?): Piece
	return { Name = name, Role = role, Size = size, Offset = offset, Shape = shape }
end

-- Medidas comuns: altura do pulso, face de fora do braço, lado do mostrador e a pulseira.
type Frame = { Wrist: number, Out: number, Face: number, Width: number, Depth: number }

local function band(frame: Frame, height: number): Piece
	return piece("Band", "Ink", { frame.Width + 0.12, height, frame.Depth + 0.12 }, { 0, frame.Wrist, 0 })
end

local function screen(frame: Frame, size: Vec, out: number, shape: "Disc"?): Piece
	return piece(WatchLayout.ScreenName, "Glow", size, { frame.Out - out, frame.Wrist, 0 }, shape)
end

local styles: { [string]: (frame: Frame) -> { Piece } } = {}

function styles.Classic(frame: Frame): { Piece }
	local wrist, out, face = frame.Wrist, frame.Out, frame.Face
	return {
		band(frame, 0.26),
		piece("Case", "Main", { 0.2, face, face }, { out - 0.12, wrist, 0 }),
		screen(frame, { 0.06, face * 0.72, face * 0.72 }, 0.24),
		piece("Stripe", "Shell", { 0.22, 0.09, face + 0.02 }, { out - 0.12, wrist + face / 2, 0 }),
		piece("Antenna", "Ink", { 0.07, 0.2, 0.07 }, { out - 0.12, wrist + face / 2 + 0.12, face * 0.34 }),
		piece("Tip", "Glow", { 0.11, 0.11, 0.11 }, { out - 0.12, wrist + face / 2 + 0.25, face * 0.34 }),
	}
end

function styles.Round(frame: Frame): { Piece }
	local wrist, out, face = frame.Wrist, frame.Out, frame.Face
	local round = face * 1.1
	return {
		band(frame, 0.22),
		piece("Case", "Main", { 0.2, round, round }, { out - 0.12, wrist, 0 }, "Disc"),
		piece("Rim", "Shell", { 0.05, round * 0.84, round * 0.84 }, { out - 0.23, wrist, 0 }, "Disc"),
		screen(frame, { 0.05, round * 0.68, round * 0.68 }, 0.27, "Disc"),
		piece("Hand", "Ink", { 0.03, round * 0.24, 0.05 }, { out - 0.3, wrist + round * 0.1, 0 }),
		piece("Crown", "Warn", { 0.14, 0.14, 0.14 }, { out - 0.12, wrist, round / 2 + 0.05 }, "Ball"),
	}
end

function styles.Rugged(frame: Frame): { Piece }
	local wrist, out, face = frame.Wrist, frame.Out, frame.Face
	local half = face / 2
	local pieces = {
		band(frame, 0.38),
		piece("Case", "Main", { 0.28, face * 1.08, face * 1.08 }, { out - 0.16, wrist, 0 }),
		screen(frame, { 0.06, face * 0.62, face * 0.62 }, 0.32),
		piece("Button", "Warn", { 0.16, 0.14, 0.1 }, { out - 0.16, wrist, half * 1.08 + 0.05 }),
	}
	-- Para-choques nos quatro cantos.
	for index, corner in { { 1, 1 }, { 1, -1 }, { -1, 1 }, { -1, -1 } } do
		table.insert(
			pieces,
			piece(
				`Bumper{index}`,
				"Ink",
				{ 0.34, 0.15, 0.15 },
				{ out - 0.17, wrist + corner[1] * half, corner[2] * half }
			)
		)
	end
	return pieces
end

function styles.Sonar(frame: Frame): { Piece }
	local wrist, out, face = frame.Wrist, frame.Out, frame.Face
	local long, narrow = face * 1.3, face * 0.82
	local middle = wrist + (long - face) / 2
	return {
		band(frame, 0.24),
		piece("Case", "Main", { 0.18, long, narrow }, { out - 0.11, middle, 0 }),
		piece(
			WatchLayout.ScreenName,
			"Glow",
			{ 0.06, long * 0.5, narrow * 0.74 },
			{ out - 0.22, middle - long * 0.16, 0 }
		),
		piece(
			"Dish",
			"Shell",
			{ 0.08, narrow * 0.6, narrow * 0.6 },
			{ out - 0.23, middle + long * 0.27, 0 },
			"Disc"
		),
		piece("Dot", "Warn", { 0.12, 0.12, 0.12 }, { out - 0.28, middle + long * 0.27, 0 }, "Ball"),
		piece("Stripe", "Shell", { 0.2, 0.08, narrow + 0.02 }, { out - 0.11, middle - long / 2, 0 }),
	}
end

-- `width`, `length` e `depth` são o tamanho do antebraço do avatar; modelo desconhecido vira o
-- clássico.
function WatchLayout.Pieces(width: number, length: number, depth: number, styleId: string?): { Piece }
	local frame: Frame = {
		Wrist = -length / 2 + math.min(0.28, length / 3),
		Out = -width / 2,
		Face = math.min(0.62, depth * 0.8),
		Width = width,
		Depth = depth,
	}
	local build = styles[styleId or "Classic"] or styles.Classic
	return build(frame)
end

function WatchLayout.Has(styleId: string): boolean
	return styles[styleId] ~= nil
end

-- Quanto a câmera anda para o lado (em studs, para a direita da tela) para quem está a `distance`
-- aparecer na fração `share` da largura (0 = borda esquerda, 0.5 = meio).
function WatchLayout.Shift(
	aspect: number,
	fieldOfViewDegrees: number,
	distance: number,
	share: number
): number
	local halfWidth = distance * math.tan(math.rad(fieldOfViewDegrees / 2)) * aspect
	return (0.5 - share) * 2 * halfWidth
end

return table.freeze(WatchLayout)
