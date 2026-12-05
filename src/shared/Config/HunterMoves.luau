--!strict
-- Movimentos do caçador (Logic/HunterMoves). Distâncias em studs, velocidades em studs/s.

return table.freeze({
	-- Distância de um ciclo completo (dois passos); o ciclo anda com o chão, sem o pé patinar.
	WalkStride = 9.9,
	RunStride = 11,
	-- Velocidades em que o andar e a corrida começam e ficam inteiros.
	WalkFrom = 1,
	WalkFull = 8,
	RunFrom = 17,
	RunFull = 21,
	-- Quanto a velocidade e a entrada ou saída dos movimentos demoram para assentar.
	SpeedSeconds = 0.15,
	BlendSeconds = 0.18,
	-- Subindo ou caindo mais rápido que isto, vale a animação do Roblox.
	AirSpeed = 12,
	-- HipHeight do boneco em que os movimentos foram feitos; o sobe e desce segue o do avatar.
	HipHeight = 2,
})
