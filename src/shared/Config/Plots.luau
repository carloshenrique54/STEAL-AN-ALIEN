--!strict
-- Terrenos dos jogadores (GDD seção 8): 8 terrenos em anel, perto das bordas do mapa.
-- Valores em studs. O centro do anel é a origem do mundo; a frente de cada base aponta para ele.

return table.freeze({
	Count = 8,
	RingRadius = 520,
	-- Lado do quadrado reservado para cada terreno.
	Size = 80,
	-- Altura do topo do chão dos terrenos.
	GroundY = 0,
})
