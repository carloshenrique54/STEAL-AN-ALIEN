--!strict
-- Parâmetros da caçada (GDD seção 9). Tempos em segundos, distâncias em studs.

return table.freeze({
	-- Esconderijos ativos no mapa e aliens soltos ao mesmo tempo.
	MaxSpots = 40,
	MaxOutside = 15,
	-- Fração das rochas de cada zona que esconde um alien; as outras estão vazias.
	OccupiedFraction = 0.6,
	-- Distância mínima entre dois esconderijos.
	MinSpotSpacing = 30,
	PlacementAttempts = 20,
	-- Sem isca, um esconderijo solta o alien sozinho a cada tantos segundos (se houver vaga).
	AmbientEmergeIntervalSeconds = 8,
	-- Quanto tempo o alien fica fora antes de voltar a se esconder.
	OutsideSeconds = 15,
	-- Frequência do laço de manutenção do servidor.
	TickSeconds = 0.5,

	-- Iscas: alcance e cone da mira, atraso até o alien sair, reserva para quem jogou a isca
	-- e intervalo mínimo entre lançamentos.
	BaitRange = 30,
	BaitConeHalfAngleDegrees = 45,
	BaitDelayMinSeconds = 2,
	BaitDelayMaxSeconds = 4,
	BaitReserveSeconds = 5,
	BaitThrowCooldownSeconds = 1,

	-- Longe da rocha (7 studs de lado), para o alien não aparecer grudado nem escondido atrás dela.
	EmergeDistance = 12,
	EmergeAttempts = 12,
})
