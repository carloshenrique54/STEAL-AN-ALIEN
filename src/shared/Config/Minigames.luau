--!strict
-- Minigames de captura: um por comportamento de fuga. Segundos; barras e posições de 0 a 1.
-- A raridade entra por Harpoon.Pull (Seconds = duração, Jerks = dificuldade). Valores preliminares.

return table.freeze({
	-- Teto da compensação de latência nos minigames de tempo certo (metade do ping).
	MaxLagSeconds = 0.25,
	-- Respiro entre o arpão acertar e o minigame valer, para dar tempo de ler a tela.
	PrepSeconds = 1.2,

	-- Não acorde: segurar enche a barra de captura e o barulho; soltar acalma.
	Dorminhoco = table.freeze({
		-- Segurar direto sempre acorda: encher o barulho (mais a folga) é mais rápido que
		-- encher a barra de qualquer raridade.
		NoiseRiseSeconds = 1.1,
		NoiseRisePerJerk = 0.05,
		MinNoiseRiseSeconds = 0.75,
		NoiseFallSeconds = 0.9,
		-- Tolerância (latência) depois de o barulho encher.
		WakeGraceSeconds = 0.2,
		-- Captura perfeita: o barulho nunca passou disto.
		PerfectNoise = 0.9,
	}),

	-- Cabo de guerra: o alien corre para um lado e o jogador puxa para o oposto.
	Corredor = table.freeze({
		SwitchMinSeconds = 1.3,
		SwitchMaxSeconds = 2.3,
		SwitchFasterPerJerk = 0.07,
		-- Depois de o alien virar, tempo para reagir sem perder nada.
		GraceSeconds = 0.6,
		-- Quanto a barra volta puxando para o lado errado (1 = na mesma velocidade que enche).
		DrainFactor = 0.6,
	}),

	-- Tempo certo: tocar no instante em que o alien bate no chão.
	Saltador = table.freeze({
		BaseHits = 3,
		LeadSeconds = 1.4,
		HopMinSeconds = 1,
		HopMaxSeconds = 1.4,
		HopFasterPerJerk = 0.04,
		WindowSeconds = 0.2,
		-- Toque dentro desta fração da janela é "perfeito" e vale este tanto a mais.
		PerfectFraction = 0.4,
		PerfectExtra = 0.5,
		-- Fração de um acerto que a barra perde num toque fora de hora.
		MissPenalty = 0.5,
		MaxMisses = 4,
		-- Pulos seguidos sem nenhum acerto até o alien escapar.
		MaxIdleHops = 5,
		HopHeight = 7,
	}),

	-- Queda de braço: tocar rápido para puxar e parar no tranco.
	Brutamontes = table.freeze({
		TapsPerSecondOfPull = 4,
		-- A barra volta o equivalente a estes toques por segundo.
		DrainTapsPerSecond = 1.5,
		-- Toques mais rápidos que isto são ignorados (autoclique).
		MinTapInterval = 0.08,
		-- A tolerância no tranco (Harpoon.GraceSeconds) encolhe com a raridade.
		GraceShorterPerJerk = 0.028,
		MinGraceSeconds = 0.42,
		-- Captura perfeita: nenhum toque depois deste tempo de tranco.
		PerfectGraceSeconds = 0.35,
	}),

	-- Cadê ele?: o alien pisca entre três pontos; tocar onde ele parou.
	Teleportador = table.freeze({
		Spots = 3,
		BaseRounds = 2,
		JerksPerExtraRound = 3,
		BaseHops = 3,
		JerksPerExtraHop = 2,
		HopSeconds = 0.6,
		HopFasterPerJerk = 0.04,
		MinHopSeconds = 0.32,
		-- Pausa antes de cada sequência (dá tempo de a mensagem chegar ao cliente).
		PauseSeconds = 0.8,
		AnswerSeconds = 3,
		AnswerShorterPerJerk = 0.12,
		MinAnswerSeconds = 1.8,
		Lives = 2,
	}),

	-- Equilíbrio: manter o marcador dentro de uma faixa que sobe e desce.
	Flutuante = table.freeze({
		-- Movimento suave (pedido do playtest): a faixa anda sempre mais devagar que o marcador.
		RiseSpeed = 0.6,
		FallSpeed = 0.55,
		BandHalfWidth = 0.19,
		BandNarrowerPerJerk = 0.009,
		MinBandHalfWidth = 0.125,
		BandAmplitude = 0.25,
		BandPeriodSeconds = 5.5,
		BandFasterPerJerk = 0.15,
		MinBandPeriodSeconds = 4.3,
		-- Balanço extra, mais curto, que torna a faixa menos previsível nos raros.
		WobblePerJerk = 0.007,
		MaxWobble = 0.045,
		WobblePeriodSeconds = 2.8,
		-- Captura perfeita: menos que isto fora da faixa, somando tudo.
		PerfectOutsideSeconds = 0.6,
		-- Folga somada à faixa no servidor (latência).
		Margin = 0.05,
		DrainFactor = 0.35,
		-- Tempo seguido fora da faixa até o alien escapar.
		OutsideTimeoutSeconds = 5,
		-- Altura (studs) que o alien sobe e desce junto com o marcador.
		AlienLift = 6,
	}),
})
