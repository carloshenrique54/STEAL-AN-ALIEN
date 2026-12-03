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
	-- Melhorar um equipamento no Laboratório ("Harpoon", "Detector" ou "Backpack").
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
	-- O disparo acertou (true) ou errou (false e entra em recarga).
	HarpoonResult = { Direction = "ToClient" },
	-- Puxão começou: (peça do alien, comportamento, dados fixos do minigame, estado).
	PullStarted = { Direction = "ToClient" },
	-- Estado do puxão: (progresso de 0 a 1, estado do minigame). Enviado ~10x/s e a cada mudança.
	PullProgress = { Direction = "ToClient" },
	-- Fim do puxão: "Captured", "Broken" ou "Escaped".
	PullEnded = { Direction = "ToClient" },
	-- O alien derrubou o caçador: (segundos no chão).
	KnockedDown = { Direction = "ToClient" },
}

return table.freeze(definitions)
