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
	-- Raio (a partir do centro do mapa) no Deserto, na frente do terreno do jogador.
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

	-- Quem fala é o BIP (docs/HISTORIA.md): frases curtas, de assistente animado.
	Texts = table.freeze({
		Walk = same("Sinal na areia! Siga a seta, chefe."),
		Bait = split(
			"Jogue a isca: olhe o montinho e aperte G.",
			"Jogue a isca: olhe o montinho e toque em ISCA."
		),
		Wait = same("Shh... tem alguém acordando."),
		-- {button} é a legenda do botão da ferramenta escolhida (Config/Loadout).
		Fire = split("Agora capture! Clique no alien ou aperte F.", "Agora capture! Toque em {button}."),
		PullFirst = split("Segure E. Muito barulho? Solte!", "Segure PUXAR. Muito barulho? Solte!"),
		Unload = split("Pegamos um! Aperte E no painel laranja.", "Pegamos um! Leve pro painel laranja."),
		Collect = split("Olha a Gosma! Aperte E no painel azul.", "Olha a Gosma! Pegue no painel azul."),
		RunnerWalk = same("Esse sinal corre! Atrás dele!"),
		PullRunner = split("Puxe pro lado contrário! Use Q e E.", "Puxe pro lado contrário!"),
		Done = same("Muito bem, chefe. O laboratório é seu."),
		-- Logo depois: o BIP apresenta o menu, com um botão para abrir.
		Watch = split(
			"Tudo o que é nosso fica aqui no relógio, chefe. Aperte M.",
			"Tudo o que é nosso fica aqui no relógio, chefe."
		),
		FreeMutation = same("A máquina acordou. A primeira é grátis!"),
	}),
})
