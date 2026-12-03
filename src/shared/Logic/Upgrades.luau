--!strict
-- Regras puras de upgrades e de valor/venda de aliens (testáveis no Lune).

local Upgrades = {}

function Upgrades.MaxLevel(costs: { number }): number
	return #costs + 1
end

-- Custo para ir do nível atual ao próximo; nil se já está no máximo.
function Upgrades.NextCost(costs: { number }, level: number): number?
	return costs[math.max(1, math.floor(level))]
end

-- Valor base do alien: produção (já com a mutação) vezes os segundos de valor da raridade.
function Upgrades.BaseValue(gosmaPerSecond: number, valueSeconds: number): number
	return gosmaPerSecond * valueSeconds
end

-- Preço de venda: fração do valor base, arredondada para baixo (nunca paga a mais).
function Upgrades.SellValue(baseValue: number, sellFraction: number): number
	return math.floor(baseValue * sellFraction)
end

return Upgrades
