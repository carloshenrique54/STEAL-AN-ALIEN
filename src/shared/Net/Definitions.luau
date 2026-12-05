--!strict
-- Todas as remotes do jogo. Direction: "ToClient" (servidor → cliente) ou "ToServer"
-- (intenção do cliente). Remotes ToServer têm Validators (um por argumento, na ordem) e
-- MaxPerSecond; o servidor descarta o que não passar.

local Validators = require(script.Parent.Validators)

export type Definition = {
	Direction: "ToClient" | "ToServer",
	Validators: { Validators.Validator }?,
	MaxPerSecond: number?,
}

local definitions: { [string]: Definition } = {
	-- Resposta dos comandos de debug, mostrada no chat do jogador.
	DebugMessage = { Direction = "ToClient" },
	-- Aviso curto ao jogador (texto no chat), ex.: "Capturou Zorp!".
	Notice = { Direction = "ToClient" },

	-- Quer correr (true) ou parou de querer. O fôlego e a velocidade são do servidor.
	Sprint = {
		Direction = "ToServer",
		Validators = { Validators.Boolean },
		MaxPerSecond = 12,
	},

	-- Caçada. O cliente só envia intenções; o servidor decide alvo, puxão e resultado.
	-- Disparar o Arpão na direção da câmera (vetor unitário).
	HarpoonFire = {
		Direction = "ToServer",
		Validators = { Validators.UnitVector3 },
		MaxPerSecond = 4,
	},
	-- Comando no minigame do puxão: 0 solta; 1 ação (segurar ou tocar); 2 esquerda; 3 direita;
	-- no "Cadê ele?", 1 a 3 escolhem o ponto. O servidor decide o que cada um faz.
	PullInput = {
		Direction = "ToServer",
		Validators = { Validators.Integer(0, 3) },
		MaxPerSecond = 25,
	},
	-- Jogar a isca (id da isca, direção da câmera). O servidor escolhe o esconderijo.
	BaitThrow = {
		Direction = "ToServer",
		Validators = { Validators.String(24), Validators.UnitVector3 },
		MaxPerSecond = 3,
	},
	-- Comprar iscas na loja (id da isca, quantidade). O servidor limita pela Gosma e pelo estoque.
	BaitBuy = {
		Direction = "ToServer",
		Validators = { Validators.String(24), Validators.Integer(1, 99) },
		MaxPerSecond = 5,
	},
	-- Comprar um aparelho na loja (id do aparelho, ex.: "Radar"). Compra única.
	GadgetBuy = {
		Direction = "ToServer",
		Validators = { Validators.String(16) },
		MaxPerSecond = 2,
	},
	-- O dono usou o computador da base: abre a janela do Laboratório.
	LabOpen = { Direction = "ToClient" },
	-- Melhorar um equipamento no computador do Laboratório ("Harpoon", "Detector" ou "Backpack").
	UpgradeBuy = {
		Direction = "ToServer",
		Validators = { Validators.String(16) },
		MaxPerSecond = 4,
	},
	-- Subir a base para o próximo nível (sem argumentos; o servidor decide o nível e o custo).
	BaseUpgrade = {
		Direction = "ToServer",
		Validators = {},
		MaxPerSecond = 2,
	},
	-- Comprar a credencial de uma zona (id da zona).
	CredentialBuy = {
		Direction = "ToServer",
		Validators = { Validators.String(16) },
		MaxPerSecond = 2,
	},
	-- Base cheia: vender um alien da mochila (id), junto ao Painel de Descarga.
	BackpackSell = {
		Direction = "ToServer",
		Validators = { Validators.String(12) },
		MaxPerSecond = 4,
	},
	-- Base cheia: trocar (id na mochila, id na câmara que será vendido).
	BackpackSwap = {
		Direction = "ToServer",
		Validators = { Validators.String(12), Validators.String(12) },
		MaxPerSecond = 4,
	},
	-- Aliens que não couberam nas câmaras: (lista da mochila, mais fraco das câmaras ou nil).
	-- Lista vazia fecha a janela.
	BackpackLeftovers = { Direction = "ToClient" },
	-- Câmara de Mutação: pedir a mutação de um alien (id), junto ao console da própria máquina.
	MutationStart = {
		Direction = "ToServer",
		Validators = { Validators.String(12) },
		MaxPerSecond = 3,
	},
	-- Aliens que podem entrar na máquina, com o preço. Lista vazia fecha a janela.
	MutationOffers = { Direction = "ToClient" },
	-- O experimento do próprio jogador terminou: (espécie, mutação).
	MutationRevealed = { Direction = "ToClient" },
	-- Mutação raríssima de alguém: (texto, mutação, posição da máquina).
	MutationAnnounce = { Direction = "ToClient" },
	-- O disparo acertou (true) ou errou (false e entra em recarga).
	HarpoonResult = { Direction = "ToClient" },
	-- Puxão começou: (peça do alien, comportamento, dados fixos do minigame, estado). Os dados
	-- fixos trazem StartedAt, o instante em que o minigame começa a valer.
	PullStarted = { Direction = "ToClient" },
	-- Estado do puxão: (progresso de 0 a 1, estado do minigame). Enviado ~10x/s e a cada mudança.
	PullProgress = { Direction = "ToClient" },
	-- Fim do puxão: ("Captured", "Broken" ou "Escaped", captura perfeita, bônus em Gosma).
	PullEnded = { Direction = "ToClient" },
	-- O alien derrubou o caçador: (segundos no chão).
	KnockedDown = { Direction = "ToClient" },

	-- Saiu do menu para o jogo: marca a abertura como vista e encerra a proteção do menu.
	IntroFinished = {
		Direction = "ToServer",
		Validators = {},
		MaxPerSecond = 2,
	},
	-- Vai começar a cena do primeiro encontro com a espécie.
	EncounterSeen = {
		Direction = "ToServer",
		Validators = { Validators.String(24) },
		MaxPerSecond = 2,
	},
	-- Gravar as configurações: (volume em %, bipe do Detector, cenas animadas, som ligado,
	-- som da captura, sons de efeitos).
	SettingsSet = {
		Direction = "ToServer",
		Validators = {
			Validators.Integer(0, 100),
			Validators.Boolean,
			Validators.Boolean,
			Validators.Boolean,
			Validators.Boolean,
			Validators.Boolean,
		},
		MaxPerSecond = 4,
	},
	-- Abriu ou fechou o relógio (só para os outros verem a pose).
	WatchState = {
		Direction = "ToServer",
		Validators = { Validators.Boolean },
		MaxPerSecond = 8,
	},
	-- Aparência: (ferramenta, cor dela, mochila, cor dela, relógio, cor dele), ids de
	-- Config/Loadout.
	LoadoutSet = {
		Direction = "ToServer",
		Validators = {
			Validators.String(16),
			Validators.String(16),
			Validators.String(16),
			Validators.String(16),
			Validators.String(16),
			Validators.String(16),
		},
		MaxPerSecond = 2,
	},
	-- Primeira experiência: pular o tutorial (o passo atual vai no atributo TutorialStep).
	TutorialSkip = {
		Direction = "ToServer",
		Validators = {},
		MaxPerSecond = 2,
	},
	-- Ao voltar: (Gosma ganha fora, segundos fora, lista de espécies que ficaram nas câmaras).
	OfflineReport = { Direction = "ToClient" },

	-- Roubo e defesa. Roubar, trancar, selar e colocar são ProximityPrompts; só o Bastão vem por
	-- aqui, sem argumentos: o servidor decide quem foi atingido.
	BatonSwing = {
		Direction = "ToServer",
		Validators = {},
		MaxPerSecond = 3,
	},
	-- Aviso na tela: (texto, "info", "good" ou "bad").
	Toast = { Direction = "ToClient" },
	-- Um alien roubado voltou para casa: (posição de onde saiu, posição da câmara, espécie, mutação).
	AlienReturned = { Direction = "ToClient" },

	-- Eventos de servidor. A agenda vai nos atributos do Workspace (EventId, EventPhase,
	-- EventEndsAt); estes são só os efeitos.
	-- Uma cápsula saiu do OVNI: (de onde, onde cai, segundos de queda).
	CapsuleDrop = { Direction = "ToClient" },
	-- Um raio da tempestade caiu num alien: (posição, mutação ganha ou nil).
	StormStrike = { Direction = "ToClient" },

	-- Um soldado atirou num invasor de zona restrita: (UserId do alvo).
	GuardShot = { Direction = "ToClient" },

	-- Teleporte pelos botões da tela (id de Config/Travel). O servidor confere e move.
	Travel = {
		Direction = "ToServer",
		Validators = { Validators.String(16) },
		MaxPerSecond = 3,
	},

	-- Mercadores. Abrir (pelo ProximityPrompt ou depois de um negócio): (id do mercador, ofertas).
	MerchantOpen = { Direction = "ToClient" },
	-- Vender ao mercador um alien da mochila: (id do mercador, id do alien).
	MerchantSell = {
		Direction = "ToServer",
		Validators = { Validators.String(24), Validators.String(16) },
		MaxPerSecond = 5,
	},
	-- Comprar iscas do mercador: (id do mercador, id da isca, quantidade).
	MerchantBuy = {
		Direction = "ToServer",
		Validators = { Validators.String(24), Validators.String(24), Validators.Integer(1, 99) },
		MaxPerSecond = 5,
	},
}

return table.freeze(definitions)
