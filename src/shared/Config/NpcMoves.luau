--!strict
-- Gestos dos mercadores e dos soldados (só visual). Poses em Logic/NpcMoves. Studs e segundos.

export type Voice = { Phrases: { string }, Pitch: number }

local voices: { [string]: Voice } = {
	Sucateiro = {
		Phrases = { "Chega mais! Pago bem!", "Tem sucata viva aí?", "Opa, freguês!" },
		Pitch = 0.75,
	},
	Cometa = {
		Phrases = { "Iscas fresquinhas, meu bem!", "Oi, sumido!", "Hoje tem desconto!" },
		Pitch = 1.35,
	},
	Colecionador = {
		Phrases = { "Eu estava à sua espera...", "Trouxe algo... raro?", "Mostre-me." },
		Pitch = 0.6,
	},
	Cosmico = {
		Phrases = { "Saudações, terráqueo!", "Zorg bliiip! Quer isca?", "Só nesta órbita!" },
		Pitch = 1.6,
	},
}

return table.freeze({
	Voices = voices,
	-- Além disto da câmera, o mercador fica só com o parado do Roblox.
	ViewDistance = 150,
	LookDistance = 24,
	TorsoTurn = 28,
	HeadTurn = 45,
	TurnSeconds = 0.3,
	-- Faísca e batida do martelo do Zé Sucata (At no chão da loja).
	Anvil = table.freeze({
		At = { 5.7, 3.35, 1.3 },
		Sound = "rbxasset://sounds/volume_slider.ogg",
		Volume = 0.45,
		Pitch = 0.55,
		Distance = 60,
	}),
	-- Quem chega perto deste ponto da frente da loja (z) é atendido, até se afastar além de Leave.
	Front = -5,
	LeaveDistance = 19,
	-- Quanto cada junta demora para alcançar a pose: tira qualquer tranco entre gestos.
	SmoothSeconds = 0.08,
	Breath = 1.6,
	GreetDistance = 15,
	GreetAgainSeconds = 25,
	GreetSeconds = 1.8,
	SpeechSeconds = 3,
	SpeechHeight = 4.2,
	DealSeconds = 2,
	-- Entrada e saída dos gestos sobre o parado.
	FadeSeconds = 0.25,
	-- Quanto dos gestos sobra para quem pede menos movimento.
	CalmAmount = 0.6,

	Soldier = table.freeze({
		LandSeconds = 0.55,
		TakeOffCrouchSeconds = 0.35,
		RaiseSeconds = 0.35,
		LoweredArm = -62,
		CrouchDrop = 0.6,
		MaxAim = 40,
		RecoilSeconds = 0.3,
	}),
})
