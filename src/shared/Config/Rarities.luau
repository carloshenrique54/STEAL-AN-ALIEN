--!strict
-- Raridades (GDD seção 5). Weight = chance por aparição na Cratera com isca comum (soma 100).
-- ValueSeconds = segundos de produção que formam o valor base do alien.
-- Color em hex para manter o módulo puro (testável no Lune).

export type RarityId = "Common" | "Uncommon" | "Rare" | "Epic" | "Legendary" | "Mythic" | "Secret"

export type Rarity = {
	Id: RarityId,
	Order: number,
	DisplayName: string,
	Color: string,
	Weight: number,
	ValueSeconds: number,
	MinGosmaPerSecond: number,
	MaxGosmaPerSecond: number,
}

local list: { Rarity } = {
	{
		Id = "Common",
		Order = 1,
		DisplayName = "Common",
		Color = "#B0B0B0",
		Weight = 60,
		ValueSeconds = 15,
		MinGosmaPerSecond = 1,
		MaxGosmaPerSecond = 5,
	},
	{
		Id = "Uncommon",
		Order = 2,
		DisplayName = "Uncommon",
		Color = "#4CD964",
		Weight = 25,
		ValueSeconds = 30,
		MinGosmaPerSecond = 8,
		MaxGosmaPerSecond = 20,
	},
	{
		Id = "Rare",
		Order = 3,
		DisplayName = "Rare",
		Color = "#2F8CFF",
		Weight = 10,
		ValueSeconds = 60,
		MinGosmaPerSecond = 40,
		MaxGosmaPerSecond = 100,
	},
	{
		Id = "Epic",
		Order = 4,
		DisplayName = "Epic",
		Color = "#A54CFF",
		Weight = 4,
		ValueSeconds = 120,
		MinGosmaPerSecond = 250,
		MaxGosmaPerSecond = 600,
	},
	{
		Id = "Legendary",
		Order = 5,
		DisplayName = "Legendary",
		Color = "#FFC21A",
		Weight = 0.9,
		ValueSeconds = 240,
		MinGosmaPerSecond = 1500,
		MaxGosmaPerSecond = 4000,
	},
	{
		Id = "Mythic",
		Order = 6,
		DisplayName = "Mythic",
		Color = "#FF4F7B",
		Weight = 0.09,
		ValueSeconds = 480,
		MinGosmaPerSecond = 12000,
		MaxGosmaPerSecond = 30000,
	},
	{
		Id = "Secret",
		Order = 7,
		DisplayName = "Secret",
		Color = "#111111",
		Weight = 0.01,
		ValueSeconds = 960,
		MinGosmaPerSecond = 150000,
		MaxGosmaPerSecond = math.huge,
	},
}

local byId: { [string]: Rarity } = {}
for _, rarity in list do
	byId[rarity.Id] = table.freeze(rarity)
end

return table.freeze({
	List = table.freeze(list),
	ById = table.freeze(byId),
})
