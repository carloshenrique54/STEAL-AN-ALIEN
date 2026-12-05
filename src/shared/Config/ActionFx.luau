--!strict
-- Efeitos de ação (só visual): disparo, fim do puxão e Gosma ganha. Contas em Logic/ActionFx.

return table.freeze({
	-- Efeitos dos outros só aparecem perto da câmera; mais velhos que isto não são desenhados.
	ViewDistance = 260,
	FreshSeconds = 1,
	Shot = table.freeze({
		Speed = 220,
		MinSeconds = 0.08,
		MaxSeconds = 0.35,
		-- Traço parado de quem pediu menos movimento.
		StillSeconds = 0.18,
		Sound = "rbxasset://sounds/action_jump.mp3",
		Pitch = 1.9,
		Volume = 0.4,
		MissSound = "rbxasset://sounds/action_jump_land.mp3",
		MissPitch = 1.25,
		MissVolume = 0.35,
	}),
	-- Até esta altura acima do chão o tiro errado levanta areia; mais alto, só uma fumaça.
	GroundReach = 3,
	Colors = table.freeze({
		Star = "#FFE15A",
		Sand = "#DEB278",
		Pebble = "#A97F52",
		Air = "#E6EEF5",
		Capture = "#8CF5FF",
		Perfect = "#FFD21F",
		Gosma = "#7CFF4F",
	}),
	Gain = table.freeze({
		-- Ganho grande: pelo menos isto e o equivalente a tantos segundos de produção.
		BigMinimum = 100,
		BigSeconds = 120,
		-- Ganhos colados somam no mesmo número.
		MergeSeconds = 0.5,
		HoldSeconds = 0.9,
		SplashCount = 14,
		SplashSpeed = 16,
		Gravity = 45,
		SplashSeconds = 0.8,
		Sound = "rbxasset://sounds/volume_slider.ogg",
		Volume = 0.35,
		Pitches = table.freeze({ 1, 1.19, 1.41, 1.68 }),
		BigPitches = table.freeze({ 1, 1.19, 1.41, 1.68, 2, 2.38 }),
		StepSeconds = 0.07,
	}),
})
