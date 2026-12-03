--!strict
-- Equipamento de caça melhorável no Laboratório (GDD seção 9). Costs[i] = custo em Gosma para
-- chegar ao nível i + 1 (o nível 1 é o inicial). O efeito de cada nível fica na Config própria:
-- Harpoon.PowerByLevel, Detector.RangeByLevel e Backpack.CapacityByLevel.
-- Os custos vêm da tabela "Equipamento de caça" do GDD (ordem Arpão, Detector, Mochila).

export type Kind = {
	Id: string,
	Order: number,
	DisplayName: string,
	Costs: { number },
}

local list: { Kind } = {
	{ Id = "Harpoon", Order = 1, DisplayName = "Arpão de Contenção", Costs = { 8_000, 400_000 } },
	{ Id = "Detector", Order = 2, DisplayName = "Detector", Costs = { 5_000, 150_000 } },
	{ Id = "Backpack", Order = 3, DisplayName = "Mochila de Contenção", Costs = { 15_000, 500_000 } },
}

local byId: { [string]: Kind } = {}
for _, kind in list do
	table.freeze(kind.Costs)
	byId[kind.Id] = table.freeze(kind)
end

return table.freeze({
	List = table.freeze(list),
	ById = table.freeze(byId),
})
