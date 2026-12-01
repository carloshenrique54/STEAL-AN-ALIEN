--!strict
-- Terrenos dos jogadores (GDD seção 8): 8 terrenos em anel ao redor do mapa de caçada.
-- Valores em studs. O centro do anel é a origem do mundo; a frente de cada base aponta para ele.

return table.freeze({
	Count = 8,
	RingRadius = 300,
	-- Lado do quadrado reservado para cada terreno.
	Size = 80,
	-- Altura do topo do chão dos terrenos.
	GroundY = 0,
})
