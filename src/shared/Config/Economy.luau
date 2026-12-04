--!strict
-- Constantes de economia (GDD seção 12). Valores preliminares; serão calibrados na Etapa 5.

return table.freeze({
	StartingGosma = 0,
	-- Teto de acúmulo por câmara, em segundos de produção.
	ChamberAccumulationCapSeconds = 30 * 60,
	-- Ganhos offline: fração da produção e limite de tempo.
	OfflineEarningsFraction = 0.5,
	OfflineEarningsCapSeconds = 4 * 60 * 60,
	-- Saídas mais curtas que isto não contam como ausência.
	OfflineMinAwaySeconds = 60,
	-- Venda: fração do valor base (já multiplicado pela mutação).
	SellFraction = 0.5,
	-- Câmara de Mutação: fração do valor base, com mínimo.
	MutationCostFraction = 0.25,
	MutationMinCost = 50,
	-- Proteção de novato, em segundos de jogo acumulado.
	NoviceProtectionSeconds = 15 * 60,
})
