--!strict
-- Corpos feitos no Blender (tools/blender) e enviados à conta como malhas com cor por vértice.
-- Medidas em unidades do raio, como em Logic/AlienRig (chão em y = -1, frente em -Z). Espécie sem
-- entrada aqui usa o corpo por peças.

export type Vec = { number }

export type Part = {
	-- Tipo de peça para Logic/AlienAnimation.
	Kind: string,
	Index: number,
	Side: number,
	Mesh: number,
	Center: Vec,
	Size: Vec,
	-- Ponto em volta do qual a peça balança.
	Pivot: Vec,
	-- Pele: recebe a cor e o acabamento da mutação.
	Skin: boolean?,
	Neon: boolean?,
	-- Malha em tons claros usada quando há mutação (a cor da peça multiplica a dos vértices).
	Plain: number?,
	-- Cor da peça para malhas brancas (as outras já trazem a cor nos vértices).
	Ink: string?,
	-- Transparência da peça quando aparece.
	Opacity: number?,
}

local function part(
	kind: string,
	index: number,
	side: number,
	mesh: number,
	center: Vec,
	size: Vec,
	pivot: Vec
): Part
	return {
		Kind = kind,
		Index = index,
		Side = side,
		Mesh = mesh,
		Center = center,
		Size = size,
		Pivot = pivot,
	}
end

local function skin(piece: Part): Part
	piece.Skin = true
	return piece
end

local function plain(mesh: number, piece: Part): Part
	piece.Plain = mesh
	return piece
end

local function ink(color: string, piece: Part): Part
	piece.Ink = color
	return piece
end

local function neon(piece: Part): Part
	piece.Neon = true
	return piece
end

local function glass(opacity: number, piece: Part): Part
	piece.Opacity = opacity
	return piece
end

local INK = "#1F4D2B"
local TIP_BASE = { 0, 0.58, 0 }
local BUBBLE = { -0.34, -0.448, -1.339 }

-- Peças "Eye" e "Shut" juntas fazem um dorminhoco: olhos fechados até acordar.
local AlienMeshes: { [string]: { Part } } = {
	-- A Bolha (tools/blender/zorp_bolha.py).
	Zorp = {
		plain(
			128629036035845,
			skin(
				part(
					"Trunk",
					1,
					0,
					84658871945487,
					{ 0, -0.098, -0.003 },
					{ 2.246, 1.743, 2.114 },
					{ 0, -0.098, -0.003 }
				)
			)
		),
		plain(
			117285456307108,
			skin(part("Antenna", 1, 0, 114123663566208, { 0, 0.782, 0 }, { 0.384, 0.44, 0.384 }, TIP_BASE))
		),
		ink(
			INK,
			part(
				"Shut",
				1,
				1,
				109076471412794,
				{ 0.406, -0.182, -0.838 },
				{ 0.452, 0.137, 0.23 },
				{ 0.406, -0.182, -0.838 }
			)
		),
		ink(
			INK,
			part(
				"Shut",
				2,
				-1,
				82522014217174,
				{ -0.406, -0.182, -0.838 },
				{ 0.451, 0.137, 0.231 },
				{ -0.406, -0.182, -0.838 }
			)
		),
		part(
			"Eye",
			1,
			1,
			121974964446942,
			{ 0.392, -0.192, -0.824 },
			{ 0.415, 0.478, 0.278 },
			{ 0.392, -0.192, -0.824 }
		),
		part(
			"Eye",
			2,
			-1,
			118854620156441,
			{ -0.392, -0.192, -0.831 },
			{ 0.414, 0.477, 0.295 },
			{ -0.392, -0.192, -0.831 }
		),
		part(
			"Mouth",
			1,
			0,
			110963729284949,
			{ 0.061, -0.586, -1.045 },
			{ 0.262, 0.122, 0.038 },
			{ 0.061, -0.586, -1.045 }
		),
		glass(0.45, part("Bubble", 1, 0, 114335926005611, BUBBLE, { 0.68, 0.68, 0.68 }, BUBBLE)),
		neon(
			part("Bubble", 2, 0, 93484092991541, { -0.211, -0.305, -1.618 }, { 0.11, 0.116, 0.054 }, BUBBLE)
		),
	},
}

return AlienMeshes
