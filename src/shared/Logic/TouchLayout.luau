--!strict
-- Posições dos botões de caça no toque. Eles se agrupam em volta do botão de pulo do Roblox,
-- no canto inferior direito, para o meio da tela ficar livre.

-- Retângulo medido a partir do canto inferior direito (Right/Bottom = distância até a borda).
export type Slot = { Right: number, Bottom: number, Width: number, Height: number }

export type Layout = {
	Jump: Slot,
	Harpoon: Slot,
	Pull: Slot,
	-- Os dois lados do Cabo de guerra (usam o lugar da Isca, escondida durante o puxão).
	PullLeft: Slot,
	PullRight: Slot,
	Bait: Slot,
	BaitSelector: Slot,
	-- Bastão Atordoante: toma o lugar do Arpão quando há um ladrão por perto.
	Baton: Slot,
}

-- O Roblox usa este limite (menor lado da tela) para escolher o tamanho do botão de pulo.
local SMALL_SCREEN_AXIS = 500
local GAP = 8

local TouchLayout = {}

local function square(right: number, bottom: number, size: number): Slot
	return { Right = right, Bottom = bottom, Width = size, Height = size }
end

function TouchLayout.Compute(width: number, height: number): Layout
	local small = math.min(width, height) <= SMALL_SCREEN_AXIS
	local jump = if small then square(25, 20, 70) else square(50, 90, 120)

	-- Arpão e Puxar ficam à esquerda do pulo, ao alcance do mesmo polegar.
	local actionRight = jump.Right + jump.Width + GAP + 5
	local actionBottom = jump.Bottom - 4
	local harpoon = square(actionRight, actionBottom, if small then 88 else 110)
	local pull = square(actionRight, actionBottom, if small then 104 else 130)

	-- A Isca fica acima do pulo; o seletor, ao lado dela e acima do Puxar.
	local baitSize = if small then 68 else 84
	local bait = square(jump.Right + (jump.Width - baitSize) // 2, jump.Bottom + jump.Height + 14, baitSize)
	local selector: Slot = {
		Right = bait.Right + bait.Width + GAP,
		Bottom = pull.Bottom + pull.Height + GAP,
		Width = if small then 112 else 130,
		Height = if small then 40 else 44,
	}

	local sideSize = if small then 80 else 110
	local pullLeft = square(actionRight, actionBottom, if small then 88 else 110)
	local pullRight = square(jump.Right + (jump.Width - sideSize) // 2, bait.Bottom, sideSize)

	return {
		Jump = jump,
		Harpoon = harpoon,
		Pull = pull,
		PullLeft = pullLeft,
		PullRight = pullRight,
		Bait = bait,
		BaitSelector = selector,
		Baton = harpoon,
	}
end

return TouchLayout
