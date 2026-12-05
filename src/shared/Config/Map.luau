--!strict
-- Cenário do mapa (docs/MAPA.md), montado pelo código: chão, borda da Cratera, Nave-Mãe cravada,
-- montanhas do horizonte e céu. Studs; cores em hex para o módulo ficar puro (testável no Lune).

local function frozen<T>(value: T): T
	return table.freeze(value :: any) :: any
end

return frozen({
	-- Muda o sorteio de formas e alturas, sem mudar as medidas.
	Seed = 51,

	-- Discos de chão. Top = altura da face de cima em relação a Plots.GroundY: cada um fica um
	-- pouco acima do de baixo, e todos abaixo dos terrenos das bases.
	Floor = frozen({
		Radius = 920,
		Thickness = 4,
		Top = -0.15,
		Color = "#D9955C",
		Canyon = frozen({ Radius = 232, Top = -0.1, Color = "#C4724B" }),
		Crater = frozen({ Radius = 112, Top = -0.05, Color = "#86566F" }),
		-- Rachaduras de luz saindo de baixo da nave.
		Cracks = frozen({
			Count = 11,
			StartRadius = 27,
			MinLength = 14,
			MaxLength = 50,
			-- Finas e curtas: largas, pareciam lasers de segurança.
			Width = 0.7,
			Color = "#965ADC",
		}),
	}),

	-- Borda de pedra entre a cerca da Cratera e o Cânion, com uma entrada em cada ângulo.
	Rim = frozen({
		Radius = 123.5,
		EntranceDegrees = frozen({ 0, 90, 180, 270 }),
		EntranceWidth = 40,
		RocksPerArc = 8,
		RockLength = 22,
		RockDepth = 7,
		MinHeight = 7,
		MaxHeight = 15,
		YawJitterDegrees = 7,
		Colors = frozen({ "#8F4638", "#A9533C", "#74384A" }),
		CapColor = "#D89A6E",
	}),

	-- A Nave-Mãe cravada no meio. As medidas valem também para a nave da abertura (Intro/Props),
	-- que termina a queda nesta mesma pose.
	Wreck = frozen({
		-- Nenhum esconderijo nem alien entra neste raio: é o InnerRadius da Cratera.
		KeepOutRadius = 30,
		Height = 3,
		PitchDegrees = 14,
		RollDegrees = -11,
		Hull = frozen({ Diameter = 34, Thickness = 5, Color = "#969EAF" }),
		Ring = frozen({ Diameter = 42, Thickness = 1.4, Color = "#00E5FF" }),
		Dome = frozen({ Diameter = 17, Offset = 2, Color = "#AAF5FF", Transparency = 0.25 }),
		Reactor = frozen({ Diameter = 15, Thickness = 2, Offset = -3, Color = "#96FF5A" }),
		-- Facho que se vê de qualquer ponto do mapa.
		Beam = frozen({
			Height = 270,
			Diameter = 5,
			Transparency = 0.45,
			HaloDiameter = 12,
			HaloTransparency = 0.86,
			Color = "#B66BFF",
		}),
		Scraps = frozen({ Count = 9, MinRadius = 21, MaxRadius = 26, Color = "#6E768A" }),
	}),

	-- Fecha o mapa: um paredão contínuo logo depois do Deserto e mesas altas atrás dele.
	Horizon = frozen({
		-- Nada do horizonte fica mais perto do centro que isto.
		MinRadius = 710,
		Cliff = frozen({
			Radius = 730,
			Segments = 60,
			SegmentLength = 84,
			Depth = 22,
			RadialJitter = 8,
			-- De baixo para cima: altura mínima, máxima, recuo para fora e cor.
			Layers = frozen({
				frozen({ MinHeight = 40, MaxHeight = 56, Setback = 0, Color = "#9A4A39" }),
				frozen({ MinHeight = 12, MaxHeight = 24, Setback = 6, Color = "#C4573B" }),
				frozen({ MinHeight = 5, MaxHeight = 10, Setback = 10, Color = "#E8B98A" }),
			}),
		}),
		Mesas = frozen({
			Count = 18,
			MinRadius = 795,
			MaxRadius = 828,
			MinWidth = 60,
			MaxWidth = 108,
			MinHeight = 95,
			MaxHeight = 175,
			-- Fatias da altura (de baixo para cima), largura relativa e cor.
			Layers = frozen({
				frozen({ Share = 0.5, Width = 1, Color = "#8E4A6B" }),
				frozen({ Share = 0.32, Width = 0.84, Color = "#B9503F" }),
				frozen({ Share = 0.18, Width = 0.72, Color = "#E3A878" }),
			}),
		}),
	}),

	-- Entardecer claro (GDD seção 3: céu roxo e laranja, nunca mapa escuro).
	Sky = frozen({
		ClockTime = 16.2,
		Brightness = 2.8,
		Ambient = "#78647C",
		OutdoorAmbient = "#B09AB4",
		Atmosphere = frozen({
			Density = 0.27,
			Offset = 0.25,
			Color = "#D4A0E8",
			Decay = "#FF8E5A",
			Glare = 0.2,
			Haze = 2,
		}),
	}),

	-- Teto de peças do cenário inteiro (celular).
	MaxParts = 1500,
})
