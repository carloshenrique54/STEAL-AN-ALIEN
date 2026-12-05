--!strict
-- Regras puras dos mercadores (testáveis no Lune). Sorteios recebem os números de fora.

export type VisitConfig = {
	FirstSeconds: number,
	GapMinSeconds: number,
	GapMaxSeconds: number,
	StaySeconds: number,
	LeavingSeconds: number,
}

export type Visit = {
	-- 1, 2, 3...: qual visita é.
	Number: number,
	StartsAt: number,
	EndsAt: number,
}

local Merchants = {}

-- Preço com desconto, nunca abaixo de 1.
function Merchants.Price(price: number, discount: number): number
	return math.max(1, math.floor(price * (1 - discount) + 0.5))
end

-- Quanto o mercador paga por um alien que valeria `sellValue` na base.
function Merchants.Offer(sellValue: number, bonus: number): number
	return math.floor(sellValue * bonus + 0.5)
end

function Merchants.FirstVisit(config: VisitConfig, openedAt: number): Visit
	local startsAt = openedAt + config.FirstSeconds
	return { Number = 1, StartsAt = startsAt, EndsAt = startsAt + config.StaySeconds }
end

-- A visita seguinte a `previous`; roll (0 a 1) escolhe o intervalo.
function Merchants.NextVisit(config: VisitConfig, previous: Visit, roll: number): Visit
	local gap = config.GapMinSeconds + (config.GapMaxSeconds - config.GapMinSeconds) * roll
	local startsAt = previous.EndsAt + gap
	return { Number = previous.Number + 1, StartsAt = startsAt, EndsAt = startsAt + config.StaySeconds }
end

-- Ciclo de estoque em que está o instante `now` (segundos do relógio) e quanto falta para o
-- próximo.
function Merchants.Cycle(now: number, seconds: number): (number, number)
	local cycle = math.floor(now / seconds)
	return cycle, math.ceil((cycle + 1) * seconds - now)
end

-- Índice (1..count) de quem faz a visita: os especiais se revezam.
function Merchants.Turn(visitNumber: number, count: number): number
	return (visitNumber - 1) % count + 1
end

-- Até `count` itens diferentes de `pool`, escolhidos por números de 0 a 1.
function Merchants.Pick(pool: { string }, count: number, roll: () -> number): { string }
	local left = table.clone(pool)
	local chosen: { string } = {}
	while #chosen < count and #left > 0 do
		local index = math.clamp(math.floor(roll() * #left) + 1, 1, #left)
		table.insert(chosen, table.remove(left, index) :: string)
	end
	return chosen
end

return Merchants
