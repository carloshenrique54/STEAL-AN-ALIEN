--!strict
-- Níveis da base (GDD seção 8). Cost em Gosma para chegar ao nível (nível 1 é o inicial).

export type BaseLevel = {
	Level: number,
	Name: string,
	Chambers: number,
	Cost: number,
	InMVP: boolean,
}

local list: { BaseLevel } = {
	{ Level = 1, Name = "Barracão Clandestino", Chambers = 6, Cost = 0, InMVP = true },
	{ Level = 2, Name = "Laboratório Secreto", Chambers = 10, Cost = 25_000, InMVP = true },
	{ Level = 3, Name = "Instalação Classificada", Chambers = 14, Cost = 1_500_000, InMVP = true },
	{ Level = 4, Name = "Complexo Subterrâneo", Chambers = 20, Cost = 100_000_000, InMVP = false },
	{ Level = 5, Name = "Área Zero", Chambers = 26, Cost = 5_000_000_000, InMVP = false },
}

for _, level in list do
	table.freeze(level)
end

return table.freeze({
	List = table.freeze(list),
	Max = #list,
})
