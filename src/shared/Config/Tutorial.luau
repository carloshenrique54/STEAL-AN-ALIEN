--!strict
-- Primeira experiência (GDD seção 2, "Primeiros 2 minutos"). Distâncias em studs, tempos em
-- segundos.

export type Text = { Keyboard: string, Touch: string }

local function same(text: string): Text
	return table.freeze({ Keyboard = text, Touch = text })
end

local function split(keyboard: string, touch: string): Text
	return table.freeze({ Keyboard = keyboard, Touch = touch })
end

return table.freeze({
	-- Montinhos de areia do tutorial: só o dono vê o sinal, joga isca e arpoa.
	FirstSpecies = "Zorp",
	RunnerSpecies = "MimiTentaculo",
	-- Raio (a partir do centro do mapa) no Deserto, atrás do terreno do jogador.
	MoundRadius = 400,
	-- O segundo montinho fica ao lado do primeiro (graus em volta do centro do mapa).
	RunnerAngleDegrees = 8,
	-- A isca no montinho não gasta estoque e o alien sai logo.
	BaitDelaySeconds = 1.2,
	-- Tempo fora do montinho antes de o alien voltar a se enterrar.
	OutsideSeconds = 600,
	-- Primeiro puxão: sem tranco, curto e impossível de falhar.
	FirstPullSeconds = 4,
	-- Distância em que o balão passa a pedir a isca (a isca alcança Hunt.BaitRange).
	BaitHintDistance = 24,

	-- A Câmara de Mutação do novato abre depois disto, com uma mutação grátis garantida.
	MutationUnlockSeconds = 5 * 60,
	FreeMutation = "Radioativo",

	Texts = table.freeze({
		Walk = same("Siga a seta até o montinho de areia no Deserto."),
		Bait = split(
			"Jogue a isca: olhe para o montinho e aperte G.",
			"Jogue a isca: olhe para o montinho e toque em ISCA."
		),
		Wait = same("Shh... tem alguém acordando."),
		Fire = split("Dispare o Arpão: clique no alien ou aperte F.", "Toque no ARPÃO para disparar."),
		PullFirst = split(
			"Segure E para puxar. Solte quando o barulho subir.",
			"Segure PUXAR. Solte quando o barulho subir."
		),
		Unload = split(
			"Volte à base e aperte E no painel laranja.",
			"Volte à base e use o painel laranja."
		),
		Collect = split(
			"A Gosma está caindo! Aperte E no painel azul.",
			"A Gosma está caindo! Use o painel azul."
		),
		RunnerWalk = same("Um sinal diferente! Siga a seta: este alien corre."),
		PullRunner = split(
			"Cada alien foge de um jeito. Q e E: puxe para o lado contrário!",
			"Cada alien foge de um jeito. Puxe para o lado contrário!"
		),
		Done = same("Muito bem! O laboratório é seu."),
		FreeMutation = same("Mutação grátis! Leve um alien à Câmara de Mutação."),
	}),
})
