--!strict
-- Geometria da HUD no toque. Os botões de caça se agrupam em volta do botão de pulo do Roblox,
-- no canto inferior direito, para o meio da tela ficar livre; os menus ficam no alto à esquerda.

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
	-- Botão redondo que troca a isca, ao lado dela e acima do Arpão.
	BaitSwap: Slot,
	-- Bastão Atordoante: toma o lugar do Arpão quando há um ladrão por perto.
	Baton: Slot,
	-- Botão redondo de correr, acima do Arpão e ao lado da troca de isca.
	Run: Slot,
}

-- O Roblox usa este limite (menor lado da tela) para escolher o tamanho do botão de pulo.
local SMALL_SCREEN_AXIS = 500
local GAP = 8

local TouchLayout = {}

-- Linha dos menus, no alto à esquerda (a partir do canto superior esquerdo da área útil).
TouchLayout.Menu = table.freeze({
	Left = 16,
	Top = 8,
	Gap = GAP,
	Height = 56,
	Widths = table.freeze({ Shop = 56, Watch = 68 }),
})

-- Botões de teleporte, numa segunda linha abaixo dos menus.
TouchLayout.Travel = table.freeze({
	Top = 8 + 56 + GAP,
	Height = 44,
	Width = 56,
})

-- O radar do toque fica abaixo dos teleportes.
TouchLayout.RadarTop = 8 + 56 + GAP + 44 + GAP

-- As faixas do alto (roubo, evento, tutorial) ficam no centro, com a largura da tela menos isto,
-- para não cobrir os menus de um lado nem a Gosma do outro.
TouchLayout.TopReserve = 430

local function square(right: number, bottom: number, size: number): Slot
	return { Right = right, Bottom = bottom, Width = size, Height = size }
end

function TouchLayout.Compute(width: number, height: number): Layout
	local small = math.min(width, height) <= SMALL_SCREEN_AXIS
	local jump = if small then square(25, 20, 70) else square(50, 90, 120)

	-- Arpão e Puxar ficam à esquerda do pulo, ao alcance do mesmo polegar.
	local actionRight = jump.Right + jump.Width + GAP + 5
	local actionBottom = jump.Bottom - 4
	local harpoon = square(actionRight, actionBottom, if small then 96 else 120)
	local pull = square(actionRight, actionBottom, if small then 104 else 130)

	-- A Isca fica acima do pulo; a troca, ao lado dela, alinhada pelo topo.
	local baitSize = if small then 68 else 84
	local bait = square(jump.Right + (jump.Width - baitSize) // 2, jump.Bottom + jump.Height + 14, baitSize)
	local swapSize = if small then 44 else 56
	local swap = square(bait.Right + bait.Width + GAP, bait.Bottom + bait.Height - swapSize, swapSize)

	local runSize = if small then 52 else 68
	local run = square(swap.Right + swap.Width + GAP, harpoon.Bottom + harpoon.Height + GAP, runSize)

	local sideSize = if small then 76 else 110
	local pullLeft = square(actionRight, actionBottom, if small then 88 else 110)
	local pullRight = square(jump.Right + (jump.Width - sideSize) // 2, bait.Bottom, sideSize)

	return {
		Jump = jump,
		Harpoon = harpoon,
		Pull = pull,
		PullLeft = pullLeft,
		PullRight = pullRight,
		Bait = bait,
		BaitSwap = swap,
		Baton = harpoon,
		Run = run,
	}
end

return TouchLayout
