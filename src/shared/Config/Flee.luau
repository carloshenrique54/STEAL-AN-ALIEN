--!strict
-- Comportamentos de fuga (GDD seção 9). Studs e segundos. Valores preliminares.

return table.freeze({
	-- Folga entre o alien e a borda da zona dele (o alien não atravessa as paredes).
	RingMargin = 3,

	-- Quase não foge, mas volta a se enterrar depressa.
	Dorminhoco = table.freeze({ OutsideSeconds = 6 }),
	-- Corre em zigue-zague, indo e voltando em volta do ponto de saída.
	Corredor = table.freeze({ RunLength = 22, RunSpeed = 10, ZigWidth = 6, ZigSeconds = 1.2 }),
	-- Pulos altos: difícil de mirar no ar, parado só entre um pulo e outro.
	Saltador = table.freeze({ HopHeight = 11, HopSeconds = 1.1, RestSeconds = 0.5, HopRadius = 6 }),
	-- Anda pesado; quem não solta no tranco é derrubado.
	Brutamontes = table.freeze({ WanderRadius = 4, WanderSpeed = 0.8, KnockdownSeconds = 1 }),
	-- Some e reaparece a alguns metros.
	Teleportador = table.freeze({ TeleportSeconds = 2.5, TeleportRadius = 12, VanishSeconds = 0.25 }),
	-- Voa em círculos e sobe quando é arpoado.
	Flutuante = table.freeze({
		CircleRadius = 7,
		CircleSpeed = 1.3,
		Height = 7,
		RiseSeconds = 1,
		ClaimLift = 6,
	}),
})
