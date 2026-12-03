--!strict
-- Câmara de Mutação (GDD seções 6 e 7). O preço está em Config/Economy e as chances em
-- Config/Mutations.

return table.freeze({
	-- Tempo do experimento: o alien fica no tubo, sem produzir.
	DurationSeconds = 8,
	-- Roleta no tubo: o alien troca de visual cada vez mais devagar e para no resultado.
	Reel = table.freeze({
		StartSeconds = 0.6,
		FirstStepSeconds = 0.18,
		StepGrowth = 1.13,
		-- Tempo parado no resultado antes de o alien sair do tubo.
		HoldSeconds = 1.6,
	}),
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
