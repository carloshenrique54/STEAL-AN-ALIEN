--!strict
-- O relógio do laboratório, como lista de peças presas na ponta do antebraço esquerdo, e a conta
-- de enquadramento de quem olha para ele. Puro, testado no Lune.

export type Vec = { number }

export type Piece = {
	Name: string,
	Size: Vec,
	-- Em relação ao centro do antebraço (-X é o lado de fora do braço esquerdo, -Y a mão).
	Offset: Vec,
	Color: string,
	Neon: boolean,
}

local INK = "#0E1016"
local SHELL = "#ECF2F7"
local CYAN = "#00E5FF"
local YELLOW = "#FFCD28"

local WatchLayout = {
	-- Nome da peça de onde sai o holograma.
	ScreenName = "Screen",
}

local function piece(name: string, size: Vec, offset: Vec, color: string, neon: boolean?): Piece
	return { Name = name, Size = size, Offset = offset, Color = color, Neon = neon == true }
end

-- `width`, `length` e `depth` são o tamanho do antebraço do avatar.
function WatchLayout.Pieces(width: number, length: number, depth: number): { Piece }
	local wrist = -length / 2 + math.min(0.28, length / 3)
	local outside = -width / 2
	local face = math.min(0.62, depth * 0.8)
	return {
		piece("Band", { width + 0.12, 0.26, depth + 0.12 }, { 0, wrist, 0 }, INK),
		piece("Case", { 0.2, face, face }, { outside - 0.12, wrist, 0 }, SHELL),
		piece(
			WatchLayout.ScreenName,
			{ 0.06, face * 0.72, face * 0.72 },
			{ outside - 0.24, wrist, 0 },
			CYAN,
			true
		),
		piece("Stripe", { 0.22, 0.09, face + 0.02 }, { outside - 0.12, wrist + face / 2, 0 }, YELLOW),
		piece("Antenna", { 0.07, 0.2, 0.07 }, { outside - 0.12, wrist + face / 2 + 0.12, face * 0.34 }, INK),
		piece(
			"Tip",
			{ 0.11, 0.11, 0.11 },
			{ outside - 0.12, wrist + face / 2 + 0.25, face * 0.34 },
			CYAN,
			true
		),
	}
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
