--!strict
-- Cenário do mapa (docs/MAPA.md), montado pelo código: chão, borda da Cratera, Nave-Mãe cravada,
-- montanhas do horizonte e céu. Studs; cores em hex para o módulo ficar puro (testável no Lune).

local function frozen<T>(value: T): T
	return table.freeze(value :: any) :: any
end

local function hill(
	style: string,
	degrees: number,
	distance: number,
	radius: number,
	topRadius: number,
	height: number,
	capRadius: number,
	capTopRadius: number,
	capHeight: number
)
	return frozen({
		Style = style,
		Degrees = degrees,
		Distance = distance,
		Radius = radius,
		TopRadius = topRadius,
		Height = height,
		Cap = frozen({ Radius = capRadius, TopRadius = capTopRadius, Height = capHeight }),
	})
end

local function dune(
	degrees: number,
	distance: number,
	length: number,
	width: number,
	height: number,
	turn: number
)
	return frozen({
		Degrees = degrees,
		Distance = distance,
		Length = length,
		Width = width,
		Height = height,
		Turn = turn,
	})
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
		-- Tons com o contorno das zonas (Margin = quanto passam da cerca).
		TintSegments = 36,
		Canyon = frozen({ Margin = 2, Top = -0.1, Color = "#C4724B" }),
		Crater = frozen({ Margin = 2, Top = -0.05, Color = "#86566F" }),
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

	-- Borda de pedra entre a cerca da Cratera e o Cânion, com uma entrada diante de cada portão.
	Rim = frozen({
		-- Quanto a borda fica para fora da cerca da Cratera.
		Offset = 13.5,
		EntranceDegrees = frozen({ 22.5, 112.5, 202.5, 292.5 }),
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
		Cliff = frozen({
			-- Contorno do mapa (Logic/Shape): chega perto das bases e se afasta entre elas.
			Outline = frozen({
				Radius = 640,
				Waves = frozen({
					frozen({ Lobes = 8, Amplitude = -32, Degrees = 0 }),
					frozen({ Lobes = 3, Amplitude = 14, Degrees = 100 }),
					frozen({ Lobes = 5, Amplitude = 10, Degrees = 33 }),
				}),
			}),
			Segments = 64,
			-- Sobra de cada trecho, para não abrir fresta no vizinho.
			Overlap = 10,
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
			-- Distância para fora do paredão.
			MinOffset = 75,
			MaxOffset = 110,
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

	-- Morros (GroundY): dois degraus (o segundo é Cap), com subida que dá para andar.
	Hills = frozen({
		Sides = 8,
		Jitter = 0.12,
		-- Por estilo: degrau de baixo, degrau de cima e topo.
		Colors = frozen({
			Desert = frozen({ "#B9613F", "#CB7A4E", "#E3A878" }),
			Canyon = frozen({ "#7E3E4E", "#A24E42", "#D08A63" }),
		}),
		List = frozen({
			-- Atrás do Deserto, entre as bases.
			hill("Desert", 22.5, 592, 42, 24, 14, 20, 8, 11),
			hill("Desert", 112.5, 596, 45, 26, 16, 22, 9, 12),
			hill("Desert", 202.5, 592, 42, 22, 13, 19, 8, 10),
			hill("Desert", 292.5, 588, 40, 22, 12, 19, 7, 10),
			-- Dentro do Cânion, longe dos portões.
			hill("Canyon", 67.5, 180, 22, 11, 9, 9, 3, 8),
			hill("Canyon", 247.5, 196, 24, 12, 10, 10, 3, 9),
		}),
	}),

	-- Dunas: Length na volta do mapa, Width atravessado; Turn gira em graus.
	Dunes = frozen({
		Sides = 8,
		Jitter = 0.1,
		-- Tamanho da crista em relação à base e quanto ela puxa para um lado.
		CrestLength = 0.45,
		CrestWidth = 0.08,
		CrestShift = 0.3,
		Color = "#E8A862",
		CrestColor = "#F6C57E",
		List = frozen({
			-- No corredor entre a cerca do Cânion e o Deserto.
			dune(67.5, 247, 74, 34, 8, 0),
			dune(157.5, 265, 70, 32, 7, 0),
			dune(247.5, 275, 76, 34, 8, 0),
			dune(337.5, 253, 66, 30, 7, 0),
			-- No Deserto.
			dune(150, 372, 62, 32, 8, 18),
			dune(166, 462, 78, 38, 10, -14),
			dune(330, 366, 68, 34, 9, -20),
			dune(345, 458, 72, 36, 9, 15),
		}),
	}),
	-- Folga em volta de morros e dunas em que nenhum esconderijo nasce (cobre a fuga).
	FeatureMargin = 18,

	-- Chão irregular: ondulações baixas de areia nas áreas livres (Logic/Relief). Dá para andar
	-- por cima, e rochas, aliens e iscas pousam na altura delas.
	Relief = frozen({
		Sides = 6,
		Jitter = 0.22,
		-- Quanto o cume pode sair do meio, em fração do raio.
		Lean = 0.18,
		Layers = frozen({ frozen({ Scale = 0.6, Rise = 0.62 }) }),
		-- Borda um pouco abaixo dos tons do chão, para não aparecer degrau.
		Bottom = -0.25,
		-- Altura máxima em fração do raio: a ladeira fica suave.
		MaxSteepness = 0.17,
		-- Distância mínima entre centros, em fração da soma dos raios (abaixo de 1 se sobrepõem).
		Spacing = 0.6,
		Attempts = 3000,
		StallRadius = 16,
		-- Folga entre a ondulação e um morro ou duna.
		FeatureGap = 4,
		Bands = frozen({
			Desert = frozen({
				Count = 68,
				MinRadius = 26,
				MaxRadius = 60,
				MinHeight = 2.4,
				MaxHeight = 6.5,
				Colors = frozen({ "#DD9C60", "#D18C55", "#E4A86B" }),
			}),
			Canyon = frozen({
				Count = 22,
				MinRadius = 13,
				MaxRadius = 27,
				MinHeight = 1.4,
				MaxHeight = 3.6,
				Colors = frozen({ "#CB7A50", "#BC6B47" }),
			}),
			Crater = frozen({
				Count = 7,
				MinRadius = 7,
				MaxRadius = 13,
				MinHeight = 0.8,
				MaxHeight = 1.8,
				Colors = frozen({ "#8F5E78", "#7E4F69" }),
			}),
		}),
	}),

	-- Montinho de areia que esconde um alien (o do tutorial).
	Mound = frozen({
		Radius = 5,
		Height = 3.6,
		Bottom = -0.25,
		Sides = 9,
		Jitter = 0.18,
		Lean = 0.12,
		-- Perfil de monte despejado: barriga larga e cume pequeno.
		Layers = frozen({
			frozen({ Scale = 0.74, Rise = 0.34 }),
			frozen({ Scale = 0.46, Rise = 0.7 }),
			frozen({ Scale = 0.2, Rise = 0.93 }),
		}),
		Color = "#E2A663",
		TopColor = "#F5C985",
		-- Torrões soltos em volta.
		Clumps = frozen({ Count = 5, Distance = 5.6, MinSize = 0.5, MaxSize = 1.2 }),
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
	MaxParts = 5200,
})
