--!strict
-- Regras puras da abertura (testáveis no Lune): em que quadro a cutscene está, quando dá para
-- pular e quanto resta da proteção de quem está no menu.

-- Mesmo formato dos quadros de Config/Intro (a lógica só olha para os segundos).
export type Shot = { Id: string, Seconds: number, Caption: string?, Speaker: string? }

local Intro = {}

function Intro.Duration(shots: { Shot }): number
	local total = 0
	for _, shot in shots do
		total += shot.Seconds
	end
	return total
end

-- Quadro no instante `t`: índice e segundos passados dentro dele. nil quando já acabou.
function Intro.At(shots: { Shot }, t: number): (number?, number)
	local start = 0
	for index, shot in shots do
		if t < start + shot.Seconds then
			return index, math.max(0, t - start)
		end
		start += shot.Seconds
	end
	return nil, 0
end

function Intro.CanSkip(t: number, after: number): boolean
	return t >= after
end

-- Segundos de proteção que restam. Fechar o menu encerra; nada estende.
function Intro.Protection(joinedAt: number, now: number, closed: boolean, limit: number): number
	if closed then
		return 0
	end
	return math.clamp(joinedAt + limit - now, 0, limit)
end

return Intro
