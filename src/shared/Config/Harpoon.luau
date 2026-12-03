--!strict
-- Arpão e puxão (GDD seção 9). Tempos em segundos, distâncias em studs. Valores preliminares.

export type PullTier = {
	-- Tempo segurando "Puxar" para encher a barra (com força 1).
	Seconds: number,
	-- Dificuldade do minigame: trancos, ritmo, rodadas, largura das faixas.
	Jerks: number,
}

return table.freeze({
	Range = 40,
	-- Meio ângulo do cone da mira assistida, à frente da câmera.
	ConeHalfAngleDegrees = 35,
	-- Recarga depois de errar (sem alvo) ou de um puxão que falhou.
	MissCooldownSeconds = 1.5,
	-- Se o jogador se afastar além de Range * TetherFactor, o cabo arrebenta.
	TetherFactor = 1.5,
	-- Altura, acima da raiz do personagem, de onde sai o disparo.
	EyeHeight = 1.5,

	-- Puxão: cada comportamento de fuga tem o seu minigame (Config/Minigames).
	-- Duração de cada tranco do Brutamontes (cabo vermelho): é preciso parar de tocar.
	JerkSeconds = 1.3,
	-- Tolerância para latência e reação: o cabo só arrebenta se o jogador ainda estiver
	-- tocando depois deste tempo desde o início do tranco.
	GraceSeconds = 0.7,
	-- Sem fazer nada certo por tanto tempo, o alien escapa.
	IdleTimeoutSeconds = 3,
	-- Duração máxima de qualquer puxão.
	MaxPullSeconds = 45,
	-- Captura sem nenhum erro paga na hora esta fração do valor de venda do alien.
	PerfectBonusFraction = 0.25,

	-- Seconds = tamanho da barra; Jerks = dificuldade. Do Rare para cima o salto é de propósito
	-- (pedido do playtest: os raros precisam dar trabalho).
	Pull = {
		Common = { Seconds = 1.5, Jerks = 0 },
		Uncommon = { Seconds = 2.5, Jerks = 1 },
		Rare = { Seconds = 5.5, Jerks = 3 },
		Epic = { Seconds = 7.5, Jerks = 5 },
		Legendary = { Seconds = 9.5, Jerks = 7 },
		Mythic = { Seconds = 11, Jerks = 8 },
		Secret = { Seconds = 13, Jerks = 10 },
	} :: { [string]: PullTier },

	-- Força do puxão por nível do Arpão (Etapa 5 vende os níveis). Divide o tempo de puxão.
	PowerByLevel = { 1, 1.25, 1.5 },
})
