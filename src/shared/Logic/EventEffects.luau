--!strict
-- Regras dos efeitos dos eventos de servidor (testável no Lune).

local EventEffects = {}

-- Instante do raio num alvo: sorteado entre agora e o último instante em que ele pode cair.
-- Se esse instante já passou, o raio cai já.
function EventEffects.StrikeAt(now: number, latest: number, random: number): number
	return now + random * math.max(0, latest - now)
end

-- Mutação de graça nunca piora um alien: só troca se multiplicar mais que a atual.
function EventEffects.IsBetterMutation(current: number?, rolled: number): boolean
	return rolled > (current or 1)
end

-- Onde o OVNI está no instante `time`, em relação ao centro da zona e ao chão. Servidor (de onde
-- a cápsula cai) e clientes (desenho) fazem a mesma conta.
function EventEffects.UfoOffset(
	radius: number,
	height: number,
	lapSeconds: number,
	time: number
): (number, number, number)
	local angle = (time % lapSeconds) / lapSeconds * math.pi * 2
	return math.cos(angle) * radius, height, math.sin(angle) * radius
end

return EventEffects
