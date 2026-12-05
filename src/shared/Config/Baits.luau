--!strict
-- Iscas (GDD seção 9). Multipliers = peso extra por raridade no sorteio; o que não aparece vale 1.
-- BaseMultipliers vale sempre: Secret só aparece com a Isca Cósmica (ou eventos, Etapa 8).
-- Valores preliminares; a calibração fica na Etapa 5.

export type Bait = {
	Id: string,
	Order: number,
	DisplayName: string,
	Price: number,
	-- O que o BIP diz dela na LOJA.
	Pitch: string,
	-- Cor da isca (hex): bolinha no esconderijo, seletor e loja, para saber qual está em uso.
	Color: string,
	-- Se definido, o jogador ganha uma isca grátis a cada tantos segundos (só a Comum).
	FreeEverySeconds: number?,
	Multipliers: { [string]: number },
}

local list: { Bait } = {
	{
		Id = "Common",
		Order = 1,
		DisplayName = "Comum",
		Price = 20,
		Pitch = "A Comum ainda sai de graça a cada 30 s, chefe.",
		Color = "#FFD21F",
		FreeEverySeconds = 30,
		Multipliers = {},
	},
	{
		-- Chance de Rare ou melhor 2× maior.
		Id = "Radioactive",
		Order = 2,
		DisplayName = "Radioativa",
		Price = 2_000,
		Pitch = "Radioativa: o dobro de chance de Raro ou melhor.",
		Color = "#39FF14",
		Multipliers = { Rare = 2, Epic = 2, Legendary = 2, Mythic = 2 },
	},
	{
		-- Chance de Epic ou melhor 3× maior, e uma pequena chance de Secret.
		Id = "Cosmic",
		Order = 3,
		DisplayName = "Cósmica",
		Price = 250_000,
		Pitch = "Cósmica: triplo de Épico ou melhor, e a única que atrai Secreto.",
		Color = "#B14DFF",
		Multipliers = { Epic = 3, Legendary = 3, Mythic = 3, Secret = 100 },
	},
}

local byId: { [string]: Bait } = {}
for _, bait in list do
	byId[bait.Id] = table.freeze(bait)
end

return table.freeze({
	-- Loja: máximo de iscas guardadas de cada tipo e quantidades dos botões de compra.
	MaxStock = 99,
	BuyQuantities = table.freeze({ 1, 5 }),
	BaseMultipliers = table.freeze({ Secret = 0 }),
	List = table.freeze(list),
	ById = table.freeze(byId),
})
