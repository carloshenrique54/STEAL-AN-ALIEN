--!strict
-- Andar e correr. Velocidades em studs por segundo, tempos em segundos.

return table.freeze({
	WalkSpeed = 16,
	RunSpeed = 22,
	-- Quanto dá para correr com o fôlego cheio, e em quanto tempo ele volta do zero.
	StaminaSeconds = 5,
	RecoverSeconds = 4,
	-- Quem zera o fôlego só volta a correr depois de recuperar esta fração.
	RestartFraction = 0.25,
	-- Abaixo desta velocidade no chão o jogador está parado e não gasta fôlego.
	MovingSpeed = 2,
})
