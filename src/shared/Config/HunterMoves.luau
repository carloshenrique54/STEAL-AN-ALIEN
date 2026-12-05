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
	-- Momentos da caçada com a ferramenta (segundos). O puxão dura enquanto o servidor disser.
	Acts = table.freeze({
		Shot = 0.45,
		Captured = 1.4,
		Perfect = 2.2,
		Escaped = 1.6,
	}),
	-- Coice no começo do disparo (também quando acerta e vira puxão).
	RecoilSeconds = 0.45,
	-- Saída suave no fim de um momento, e a passagem de um momento para outro.
	ActOutSeconds = 0.25,
	ActInSeconds = 0.12,
	-- Puxão recebido há mais que isto sem o servidor encerrar é ignorado.
	PullMaxSeconds = 90,
})
