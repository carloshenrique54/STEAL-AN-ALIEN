--!strict
-- Equipamento de caça (GDD seção 9) e segurança da base (seção 10) melhoráveis no Laboratório.
-- Costs[i] = custo em Gosma para chegar ao nível i + 1 (o nível 1 é o inicial). O efeito de cada
-- nível fica na Config própria: Harpoon.PowerByLevel, Detector.RangeByLevel,
-- Backpack.CapacityByLevel, Security.Door.LockSecondsByLevel e Security.Seal.SlotsByLevel.
-- Os custos do equipamento vêm da tabela do GDD (ordem Arpão, Detector, Mochila); os da
-- segurança o GDD não fixa e são preliminares.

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
	{ Id = "DoorLock", Order = 4, DisplayName = "Trava da Porta", Costs = { 10_000, 200_000 } },
	{ Id = "SealedChamber", Order = 5, DisplayName = "Câmaras Seladas", Costs = { 40_000, 800_000 } },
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
