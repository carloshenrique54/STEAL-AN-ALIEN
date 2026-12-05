--!strict
-- Modelos das ferramentas de captura e das mochilas, como listas de peças (puro, testado no
-- Lune; montadas por shared/Visual/Gear). Size é a caixa da peça no referencial do modelo; num
-- cilindro, Axis diz para onde aponta o eixo.
--
-- Ferramenta: a origem é a mão, a frente é -Z.
-- Mochila: a origem é o centro do vidro, as costas do jogador ficam em -Z e quem olha de trás vê
-- as bolinhas dos aliens (a grade de Config/Backpack.Tank precisa continuar à mostra).

export type Role = "Main" | "Metal" | "Dark" | "Glass" | "Field" | "Glow"

export type Part = {
	Name: string,
	Shape: "Block" | "Ball" | "Cylinder",
	Size: { number },
	At: { number },
	Role: Role,
	Axis: ("X" | "Y" | "Z")?,
	-- Inclinação em graus em volta de X.
	Tilt: number?,
}

export type Model = {
	Parts: { Part },
}

export type Tool = {
	Parts: { Part },
	-- De onde sai o cabo.
	Muzzle: { number },
}

local function block(name: string, role: Role, size: { number }, at: { number }, tilt: number?): Part
	return { Name = name, Shape = "Block", Role = role, Size = size, At = at, Tilt = tilt }
end

local function ball(name: string, role: Role, diameter: number, at: { number }): Part
	return { Name = name, Shape = "Ball", Role = role, Size = { diameter, diameter, diameter }, At = at }
end

-- Cilindro de comprimento `length` ao longo de `axis`.
local function tube(
	name: string,
	role: Role,
	axis: "X" | "Y" | "Z",
	length: number,
	diameter: number,
	at: { number }
): Part
	local size = { diameter, diameter, diameter }
	size[if axis == "X" then 1 elseif axis == "Y" then 2 else 3] = length
	return { Name = name, Shape = "Cylinder", Role = role, Axis = axis, Size = size, At = at }
end

local function grip(): Part
	return block("Grip", "Dark", { 0.3, 0.75, 0.35 }, { 0, -0.15, 0.05 }, -15)
end

local tools: { [string]: Tool } = {
	Harpoon = {
		Parts = {
			grip(),
			block("Body", "Main", { 0.52, 0.56, 1.6 }, { 0, 0.36, -0.45 }),
			block("Stock", "Dark", { 0.38, 0.42, 0.5 }, { 0, 0.3, 0.58 }),
			block("Sight", "Dark", { 0.14, 0.2, 0.5 }, { 0, 0.74, -0.35 }),
			tube("Barrel", "Metal", "Z", 1.3, 0.28, { 0, 0.4, -1.88 }),
			tube("Collar", "Main", "Z", 0.2, 0.46, { 0, 0.4, -1.32 }),
			tube("Reel", "Metal", "X", 0.22, 0.74, { 0.37, 0.3, -0.25 }),
			tube("ReelCore", "Glow", "X", 0.26, 0.32, { 0.39, 0.3, -0.25 }),
			block("BarbLeft", "Metal", { 0.12, 0.12, 0.5 }, { -0.19, 0.4, -2.48 }),
			block("BarbRight", "Metal", { 0.12, 0.12, 0.5 }, { 0.19, 0.4, -2.48 }),
			ball("Tip", "Glow", 0.36, { 0, 0.4, -2.68 }),
		},
		Muzzle = { 0, 0.4, -2.86 },
	},
	Vacuum = {
		Parts = {
			grip(),
			tube("Canister", "Main", "Z", 1.1, 0.9, { 0, 0.45, -0.25 }),
			ball("Dome", "Glass", 0.84, { 0, 0.45, 0.35 }),
			ball("Swirl", "Glow", 0.38, { 0, 0.45, 0.4 }),
			block("Handle", "Dark", { 0.16, 0.2, 0.8 }, { 0, 1.08, -0.2 }),
			block("HandlePost", "Dark", { 0.16, 0.3, 0.16 }, { 0, 0.94, -0.52 }),
			tube("Neck", "Metal", "Z", 0.42, 0.44, { 0, 0.45, -1.0 }),
			tube("Funnel1", "Main", "Z", 0.26, 0.66, { 0, 0.45, -1.32 }),
			tube("Funnel2", "Metal", "Z", 0.26, 0.92, { 0, 0.45, -1.56 }),
			tube("Funnel3", "Main", "Z", 0.26, 1.18, { 0, 0.45, -1.8 }),
			tube("Mouth", "Dark", "Z", 0.06, 0.96, { 0, 0.45, -1.95 }),
			tube("MouthCore", "Glow", "Z", 0.08, 0.34, { 0, 0.45, -1.96 }),
		},
		Muzzle = { 0, 0.45, -2.02 },
	},
	Tractor = {
		Parts = {
			grip(),
			ball("Core", "Main", 0.94, { 0, 0.45, -0.15 }),
			tube("Back", "Metal", "Z", 0.4, 0.5, { 0, 0.45, 0.42 }),
			ball("Knob", "Glow", 0.28, { 0, 0.45, 0.68 }),
			block("Fin", "Main", { 0.12, 0.5, 0.55 }, { 0, 1.02, 0.02 }, -20),
			tube("Dish", "Metal", "Z", 0.16, 1.1, { 0, 0.45, -0.68 }),
			tube("Rod", "Metal", "Z", 1.1, 0.18, { 0, 0.45, -1.3 }),
			tube("Ring1", "Glow", "Z", 0.12, 0.82, { 0, 0.45, -1.0 }),
			tube("Ring2", "Main", "Z", 0.12, 0.64, { 0, 0.45, -1.34 }),
			tube("Ring3", "Glow", "Z", 0.12, 0.48, { 0, 0.45, -1.66 }),
			ball("Emitter", "Glow", 0.34, { 0, 0.45, -1.96 }),
		},
		Muzzle = { 0, 0.45, -2.14 },
	},
}

local packs: { [string]: Model } = {
	Tank = {
		Parts = {
			block("Glass", "Glass", { 1.8, 2.4, 1 }, { 0, 0, 0 }),
			block("Top", "Main", { 1.92, 0.22, 1 }, { 0, 1.31, 0 }),
			block("Bottom", "Main", { 1.92, 0.22, 1 }, { 0, -1.31, 0 }),
			tube("Valve", "Metal", "Y", 0.3, 0.4, { 0, 1.57, 0 }),
			tube("PipeLeft", "Metal", "Y", 2.2, 0.22, { -1.02, 0, 0.1 }),
			tube("PipeRight", "Metal", "Y", 2.2, 0.22, { 1.02, 0, 0.1 }),
			ball("Lamp", "Glow", 0.2, { 0, -1.31, 0.52 }),
		},
	},
	Dome = {
		Parts = {
			block("Glass", "Glass", { 1.8, 2.3, 1 }, { 0, 0, 0 }),
			tube("Roof", "Glass", "X", 1.8, 1, { 0, 1.15, 0 }),
			tube("Base", "Main", "X", 1.9, 0.8, { 0, -1.52, 0 }),
			block("HoopLeft", "Main", { 0.14, 2.4, 0.5 }, { -0.96, 0, 0 }),
			block("HoopRight", "Main", { 0.14, 2.4, 0.5 }, { 0.96, 0, 0 }),
			tube("Antenna", "Metal", "Y", 0.7, 0.1, { 0.55, 1.9, 0 }),
			ball("Beacon", "Glow", 0.3, { 0.55, 2.3, 0 }),
		},
	},
	Rocket = {
		Parts = {
			block("Glass", "Glass", { 1.7, 2.4, 1 }, { 0, 0, 0 }),
			block("Top", "Main", { 1.7, 0.2, 0.9 }, { 0, 1.3, 0 }),
			block("Bottom", "Metal", { 1.7, 0.2, 0.9 }, { 0, -1.3, 0 }),
			tube("TankLeft", "Main", "Y", 2.2, 0.6, { -1.17, -0.1, 0 }),
			tube("TankRight", "Main", "Y", 2.2, 0.6, { 1.17, -0.1, 0 }),
			ball("NoseLeft", "Metal", 0.6, { -1.17, 1.05, 0 }),
			ball("NoseRight", "Metal", 0.6, { 1.17, 1.05, 0 }),
			tube("NozzleLeft", "Dark", "Y", 0.3, 0.44, { -1.17, -1.34, 0 }),
			tube("NozzleRight", "Dark", "Y", 0.3, 0.44, { 1.17, -1.34, 0 }),
			ball("FlameLeft", "Glow", 0.3, { -1.17, -1.58, 0 }),
			ball("FlameRight", "Glow", 0.3, { 1.17, -1.58, 0 }),
			block("FinLeft", "Metal", { 0.14, 0.7, 0.5 }, { -1.53, -0.85, 0 }),
			block("FinRight", "Metal", { 0.14, 0.7, 0.5 }, { 1.53, -0.85, 0 }),
		},
	},
	Cage = {
		Parts = {
			block("Field", "Field", { 1.7, 2.4, 0.9 }, { 0, 0, 0 }),
			block("Top", "Main", { 2, 0.26, 1 }, { 0, 1.33, 0 }),
			block("Bottom", "Main", { 2, 0.26, 1 }, { 0, -1.33, 0 }),
			tube("BarFrontLeft", "Glow", "Y", 2.4, 0.16, { -0.9, 0, -0.4 }),
			tube("BarFrontRight", "Glow", "Y", 2.4, 0.16, { 0.9, 0, -0.4 }),
			tube("BarBackLeft", "Glow", "Y", 2.4, 0.16, { -0.9, 0, 0.4 }),
			tube("BarBackRight", "Glow", "Y", 2.4, 0.16, { 0.9, 0, 0.4 }),
			ball("Knob", "Main", 0.46, { 0, 1.56, 0 }),
		},
	},
}

-- Figuras que o relógio mostra e que não existem como modelo no jogo. A origem é o meio da figura
-- e a frente é -Z.
export type Figure = {
	Parts: { Part },
	-- Cor das peças "Main" e "Glow".
	Color: string,
}

local figures: { [string]: Figure } = {
	Detector = {
		Color = "#3DD6F5",
		Parts = {
			block("Grip", "Dark", { 0.45, 0.9, 0.4 }, { 0, -0.85, 0 }),
			block("Body", "Main", { 1.4, 1.1, 0.5 }, { 0, 0.1, 0 }),
			block("Screen", "Dark", { 1.05, 0.7, 0.08 }, { 0, 0.15, -0.27 }),
			ball("Blip", "Glow", 0.2, { 0.22, 0.28, -0.32 }),
			ball("Dot", "Glow", 0.12, { -0.2, 0.02, -0.32 }),
			tube("Antenna", "Metal", "Y", 0.7, 0.12, { 0.45, 0.95, 0 }),
			ball("Tip", "Glow", 0.3, { 0.45, 1.35, 0 }),
		},
	},
	DoorLock = {
		Color = "#FFCD28",
		Parts = {
			block("Body", "Main", { 1.5, 1.25, 0.55 }, { 0, -0.4, 0 }),
			tube("Left", "Metal", "Y", 0.75, 0.24, { -0.42, 0.55, 0 }),
			tube("Right", "Metal", "Y", 0.75, 0.24, { 0.42, 0.55, 0 }),
			tube("Top", "Metal", "X", 1.08, 0.24, { 0, 0.95, 0 }),
			ball("Hole", "Dark", 0.32, { 0, -0.3, -0.24 }),
			block("Slot", "Dark", { 0.15, 0.4, 0.1 }, { 0, -0.55, -0.27 }),
		},
	},
	SealedChamber = {
		Color = "#96FF5A",
		Parts = {
			tube("Foot", "Metal", "Y", 0.35, 1.4, { 0, -0.95, 0 }),
			tube("Glass", "Glass", "Y", 1.55, 1.15, { 0, 0, 0 }),
			tube("Cap", "Metal", "Y", 0.3, 1.4, { 0, 0.92, 0 }),
			ball("Guest", "Glow", 0.6, { 0, -0.35, 0 }),
			tube("Seal", "Main", "Y", 0.2, 1.25, { 0, 0.35, 0 }),
			ball("Knob", "Dark", 0.3, { 0, 1.2, 0 }),
		},
	},
	Base = {
		Color = "#00E5FF",
		Parts = {
			block("House", "Main", { 2.1, 0.95, 1.4 }, { 0, -0.55, 0 }),
			block("Roof", "Metal", { 2.3, 0.18, 1.6 }, { 0, 0.02, 0 }),
			ball("Dome", "Glass", 1.1, { -0.25, 0.25, 0 }),
			block("Door", "Dark", { 0.48, 0.6, 0.08 }, { 0, -0.72, -0.72 }),
			block("WindowLeft", "Glow", { 0.34, 0.26, 0.08 }, { -0.65, -0.45, -0.72 }),
			block("WindowRight", "Glow", { 0.34, 0.26, 0.08 }, { 0.65, -0.45, -0.72 }),
			tube("Antenna", "Metal", "Y", 0.8, 0.1, { 0.8, 0.5, 0.3 }),
			ball("Light", "Glow", 0.24, { 0.8, 0.98, 0.3 }),
		},
	},
	-- Pote de isca; a cor de verdade é a de cada isca.
	Bait = {
		Color = "#FFD21F",
		Parts = {
			tube("Foot", "Dark", "Y", 0.22, 1.5, { 0, -1.05, 0 }),
			tube("Jar", "Glass", "Y", 1.6, 1.4, { 0, -0.14, 0 }),
			ball("Lure", "Glow", 0.86, { 0, -0.38, 0 }),
			ball("Bit", "Main", 0.4, { 0.26, 0.24, -0.2 }),
			ball("Speck", "Main", 0.26, { -0.3, 0.14, -0.24 }),
			tube("Lid", "Metal", "Y", 0.3, 1.55, { 0, 0.8, 0 }),
			tube("Cap", "Main", "Y", 0.24, 0.8, { 0, 1.06, 0 }),
			ball("Knob", "Dark", 0.3, { 0, 1.28, 0 }),
		},
	},
	-- O Radar de Bolso: um celular de caçador.
	Radar = {
		Color = "#7CFF6B",
		Parts = {
			block("Case", "Dark", { 1.5, 2.3, 0.35 }, { 0, -0.1, 0 }),
			block("Screen", "Metal", { 1.2, 1.35, 0.06 }, { 0, 0.18, -0.19 }),
			tube("Dial", "Dark", "Z", 0.08, 1.05, { 0, 0.18, -0.2 }),
			ball("Center", "Glow", 0.18, { 0, 0.18, -0.26 }),
			ball("Blip", "Glow", 0.24, { 0.28, 0.42, -0.26 }),
			block("Button", "Main", { 0.6, 0.24, 0.1 }, { 0, -0.88, -0.2 }),
			tube("Antenna", "Metal", "Y", 0.45, 0.14, { 0.45, 1.25, 0 }),
			ball("Tip", "Glow", 0.26, { 0.45, 1.5, 0 }),
		},
	},
	-- A cor de verdade é a da cerca da zona.
	Credential = {
		Color = "#4FA8FF",
		Parts = {
			block("Badge", "Main", { 1.6, 2, 0.16 }, { 0, -0.1, 0 }),
			block("Stripe", "Dark", { 1.6, 0.3, 0.06 }, { 0, 0.6, -0.1 }),
			block("Photo", "Metal", { 0.75, 0.68, 0.06 }, { 0, 0.02, -0.1 }),
			ball("EyeLeft", "Dark", 0.15, { -0.16, 0.08, -0.14 }),
			ball("EyeRight", "Dark", 0.15, { 0.16, 0.08, -0.14 }),
			block("Line", "Dark", { 1.1, 0.12, 0.06 }, { 0, -0.55, -0.1 }),
			block("Short", "Dark", { 0.7, 0.12, 0.06 }, { -0.2, -0.82, -0.1 }),
			block("Clip", "Metal", { 0.45, 0.3, 0.22 }, { 0, 1.05, 0 }),
			ball("Stamp", "Glow", 0.28, { 0.5, -0.82, -0.1 }),
		},
	},
}

return table.freeze({ Tools = tools, Packs = packs, Figures = figures })
