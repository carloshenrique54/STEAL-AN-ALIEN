--!strict
-- Câmara de Mutação (GDD seções 6 e 7). O preço está em Config/Economy e as chances em
-- Config/Mutations.

return table.freeze({
	-- Tempo do experimento: o alien fica no tubo, sem produzir.
	DurationSeconds = 8,
	-- Distância máxima do console para pedir uma mutação.
	UseDistance = 16,
	-- Aviso no servidor: esta mutação (ou melhor) em aliens desta raridade (ou maior).
	NoticeMinMutation = "Dourado",
	NoticeMinRarity = "Epic",
	-- Faixa em tela cheia, com clarão para quem está perto.
	BannerMinMutation = "Cosmico",
	BannerMinRarity = "Legendary",
	FlashRadius = 60,
})
