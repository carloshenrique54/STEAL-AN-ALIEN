--!strict
-- Mochila de Contenção (GDD seção 9): capacidade por nível do equipamento (2 → 4 → 6 aliens).
-- Os níveis 2 e 3 são vendidos na Etapa 5.

return table.freeze({
	CapacityByLevel = table.freeze({ 2, 4, 6 }),

	-- Tanque nas costas (studs): as bolinhas precisam caber nele com a capacidade máxima.
	Tank = table.freeze({
		Width = 1.8,
		Height = 2.4,
		Depth = 1,
		Columns = 2,
		BallSize = 0.7,
		BallStep = 0.76,
	}),

	-- Distância máxima (studs) do Painel de Descarga para vender ou trocar aliens da mochila.
	ManageDistance = 18,
})
