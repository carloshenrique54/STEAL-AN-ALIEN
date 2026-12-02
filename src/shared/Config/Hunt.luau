--!strict
-- Parâmetros da caçada (GDD seção 9). Tempos em segundos, distâncias em studs.

return table.freeze({
	-- Esconderijos ativos no mapa e aliens soltos ao mesmo tempo.
	MaxSpots = 40,
	MaxOutside = 15,
	-- Distância mínima entre dois esconderijos.
	MinSpotSpacing = 30,
	PlacementAttempts = 20,
	-- Sem isca, um esconderijo solta o alien sozinho a cada tantos segundos (se houver vaga).
	AmbientEmergeIntervalSeconds = 8,
	-- Quanto tempo o alien fica fora antes de voltar a se esconder.
	OutsideSeconds = 15,
	-- Frequência do laço de manutenção do servidor.
	TickSeconds = 1,
})
