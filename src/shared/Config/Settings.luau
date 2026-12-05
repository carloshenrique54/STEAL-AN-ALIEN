--!strict
-- Configurações do jogador (só o básico). Volume em porcentagem.

return table.freeze({
	VolumeStep = 25,
	Defaults = table.freeze({
		Volume = 100,
		-- Silenciar tudo, as músicas do fim do puxão ou os sons de disparo e Gosma.
		Sound = true,
		CaptureSound = true,
		EffectSounds = true,
		DetectorSound = true,
		-- Cenas de primeiro encontro, captura e fuga.
		Animations = true,
	}),
	-- O cliente junta os toques seguidos e grava uma vez só.
	SendDelaySeconds = 0.5,
})
