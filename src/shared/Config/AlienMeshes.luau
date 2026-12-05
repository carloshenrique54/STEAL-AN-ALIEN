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

local function neon(piece: Part): Part
	piece.Neon = true
	return piece
end

local EYE_SIZE_Y = 0.594
local ANTENNA_BASE = { 0, 1.05, 0 }

local AlienMeshes: { [string]: { Part } } = {
	Zorp = {
		skin(
			part(
				"Trunk",
				1,
				0,
				98759326102063,
				{ 0, 0.181, 0.086 },
				{ 2.248, 1.867, 2.247 },
				{ 0, 0.181, 0.086 }
			)
		),
		part(
			"Eye",
			1,
			1,
			136059033979890,
			{ 0.363, 0.124, -0.902 },
			{ 0.505, EYE_SIZE_Y, 0.315 },
			{ 0.363, 0.124, -0.902 }
		),
		part(
			"Eye",
			2,
			-1,
			132135269719847,
			{ -0.363, 0.124, -0.915 },
			{ 0.505, EYE_SIZE_Y, 0.339 },
			{ -0.363, 0.124, -0.915 }
		),
		part(
			"Mouth",
			1,
			0,
			121312123585638,
			{ 0, -0.273, -1.012 },
			{ 0.313, 0.194, 0.053 },
			{ 0, -0.273, -1.012 }
		),
		skin(
			part(
				"Foot",
				1,
				1,
				91127646592165,
				{ 0.47, -0.778, -0.544 },
				{ 0.62, 0.356, 0.788 },
				{ 0.45, -0.65, -0.35 }
			)
		),
		skin(
			part(
				"Foot",
				2,
				-1,
				75842405030172,
				{ -0.47, -0.778, -0.544 },
				{ 0.62, 0.356, 0.788 },
				{ -0.45, -0.65, -0.35 }
			)
		),
		skin(
			part(
				"Arm",
				1,
				1,
				93345037454580,
				{ 1.154, -0.31, -0.24 },
				{ 0.478, 0.526, 0.39 },
				{ 0.95, -0.12, -0.22 }
			)
		),
		skin(
			part(
				"Arm",
				2,
				-1,
				127929293287233,
				{ -1.153, -0.31, -0.24 },
				{ 0.476, 0.526, 0.39 },
				{ -0.95, -0.12, -0.22 }
			)
		),
		skin(
			part(
				"Antenna",
				1,
				0,
				113777705681982,
				{ -0.186, 1.33, -0.017 },
				{ 0.502, 0.667, 0.161 },
				ANTENNA_BASE
			)
		),
		neon(part("Antenna", 1, 0, 124237737784216, { -0.5, 1.6, -0.065 }, { 0.3, 0.3, 0.3 }, ANTENNA_BASE)),
	},
}

return AlienMeshes
