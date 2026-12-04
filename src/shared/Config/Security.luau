--!strict
-- Roubo e defesa (GDD seção 10). Tempos em segundos, distâncias em studs. O que o GDD não fixa
-- (alcance do Bastão, ritmo dos lasers, tempo máximo carregando, fiscalização) é preliminar.
-- A duração da proteção de novato fica em Config/Economy e os custos em Config/Upgrades.

return table.freeze({
	Steal = table.freeze({
		HoldSeconds = 2,
		PromptDistance = 7,
		-- Distância máxima aceita pelo servidor até a câmara (folga para o atraso da rede).
		ReachDistance = 12,
		-- Quem carrega fica esta fração mais lento.
		CarrySlowFraction = 0.35,
		-- Passado este tempo, o alien escapa e volta para casa (ninguém segura um alien parado).
		MaxCarrySeconds = 150,
		-- O mesmo ladrão só tem sucesso contra a mesma vítima uma vez neste intervalo.
		VictimCooldownSeconds = 10 * 60,
		-- Quem vale mais que isto vezes o laboratório da vítima não consegue roubá-la.
		PredatorRatio = 20,
	}),

	-- Fiscalização do servidor sobre quem carrega (teleporte ou velocidade adulterada devolvem
	-- o alien). A distância é medida no plano, a cada janela.
	CarryCheck = table.freeze({
		WindowSeconds = 1,
		SpeedTolerance = 1.5,
		SlackStuds = 6,
		-- Janelas seguidas acima do limite.
		Strikes = 2,
		-- Um salto deste tamanho entre duas medições vale na hora.
		TeleportStuds = 40,
	}),

	Baton = table.freeze({
		Range = 10,
		StunSeconds = 2,
		CooldownSeconds = 1.2,
		-- No toque, o botão do Bastão aparece com um ladrão a esta distância.
		ButtonRange = 24,
	}),

	Door = table.freeze({
		-- Duração da Trava por nível do upgrade (Config/Upgrades.DoorLock).
		LockSecondsByLevel = table.freeze({ 60, 75, 90 }),
		-- Recarga contada a partir do fim da trava.
		CooldownSeconds = 60,
		-- Porta trancada sozinha depois de perder um alien.
		ShieldSeconds = 2 * 60,
		HoldSeconds = 0.5,
		PromptDistance = 7,
		ReachDistance = 12,
	}),

	Seal = table.freeze({
		-- Câmaras Seladas por nível do upgrade (Config/Upgrades.SealedChamber).
		SlotsByLevel = table.freeze({ 1, 2, 3 }),
		HoldSeconds = 0.5,
		PromptDistance = 7,
	}),

	Lasers = table.freeze({
		MinBaseLevel = 3,
		OnSeconds = 1.4,
		OffSeconds = 1.6,
		-- Depth = distância para dentro a partir da porta; Phase = atraso do ritmo.
		Rows = table.freeze({
			table.freeze({ Depth = 6.5, Phase = 0 }),
			table.freeze({ Depth = 3, Phase = 0.5 }),
		}),
		-- Meia espessura da faixa em que o feixe pega.
		HalfThickness = 0.9,
		-- O feixe pisca fraco antes de ligar.
		WarnSeconds = 0.4,
		-- O servidor ignora o começo e o fim de cada acendimento (atraso da rede).
		GraceSeconds = 0.15,
	}),

	-- A partir desta raridade, quem carrega ganha um holofote vermelho visto por todo o servidor.
	SpotlightMinRarity = "Mythic",
})
