--!strict
-- Contas das peças que correm pelo facho das ferramentas.

local CableShape = {}

-- Posição (0 a 1) da peça `index` de `count`, correndo `speed` voltas por segundo, bem espaçadas.
function CableShape.Travel(index: number, count: number, time: number, speed: number): number
	return (index / count + time * speed) % 1
end

-- Ângulo na espiral: braço `arm` de `arms`, a `along` do caminho, com `turns` voltas e giro `spin`.
function CableShape.Swirl(arm: number, arms: number, along: number, turns: number, spin: number): number
	return arm / arms * math.pi * 2 + along * turns * math.pi * 2 + spin
end

return CableShape
