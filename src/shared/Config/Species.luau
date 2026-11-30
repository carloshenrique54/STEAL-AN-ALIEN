--!strict
-- Espécies do MVP (GDD seção 4). Behavior = comportamento de fuga na caçada (seção 9).
-- Rig = família de rig compartilhada (Biped, Blob, Floater) — atribuição provisória até a arte.

export type Behavior = "Dorminhoco" | "Corredor" | "Saltador" | "Brutamontes" | "Teleportador" | "Flutuante"
export type Rig = "Biped" | "Blob" | "Floater"

export type Species = {
	Id: string,
	Order: number,
	DisplayName: string,
	Rarity: string,
	GosmaPerSecond: number,
	Behavior: Behavior,
	Rig: Rig,
}

local list: { Species } = {
	{
		Id = "Zorp",
		Order = 1,
		DisplayName = "Zorp",
		Rarity = "Common",
		GosmaPerSecond = 2,
		Behavior = "Dorminhoco",
		Rig = "Blob",
	},
	{
		Id = "Ozzo",
		Order = 2,
		DisplayName = "Ozzo",
		Rarity = "Common",
		GosmaPerSecond = 1,
		Behavior = "Corredor",
		Rig = "Biped",
	},
	{
		Id = "Blib",
		Order = 3,
		DisplayName = "Blib",
		Rarity = "Common",
		GosmaPerSecond = 3,
		Behavior = "Saltador",
		Rig = "Blob",
	},
	{
		Id = "Pipoco",
		Order = 4,
		DisplayName = "Pipoco",
		Rarity = "Common",
		GosmaPerSecond = 4,
		Behavior = "Saltador",
		Rig = "Blob",
	},
	{
		Id = "Glub",
		Order = 5,
		DisplayName = "Glub",
		Rarity = "Uncommon",
		GosmaPerSecond = 10,
		Behavior = "Dorminhoco",
		Rig = "Biped",
	},
	{
		Id = "FritzAntena",
		Order = 6,
		DisplayName = "Fritz Antena",
		Rarity = "Uncommon",
		GosmaPerSecond = 14,
		Behavior = "Saltador",
		Rig = "Biped",
	},
	{
		Id = "MimiTentaculo",
		Order = 7,
		DisplayName = "Mimi Tentáculo",
		Rarity = "Uncommon",
		GosmaPerSecond = 18,
		Behavior = "Corredor",
		Rig = "Blob",
	},
	{
		Id = "Glorbo",
		Order = 8,
		DisplayName = "Glorbo",
		Rarity = "Rare",
		GosmaPerSecond = 60,
		Behavior = "Brutamontes",
		Rig = "Biped",
	},
	{
		Id = "Bonk",
		Order = 9,
		DisplayName = "Bonk",
		Rarity = "Rare",
		GosmaPerSecond = 75,
		Behavior = "Brutamontes",
		Rig = "Biped",
	},
	{
		Id = "Sputnik",
		Order = 10,
		DisplayName = "Sputnik",
		Rarity = "Rare",
		GosmaPerSecond = 90,
		Behavior = "Flutuante",
		Rig = "Floater",
	},
	{
		Id = "Gorbul",
		Order = 11,
		DisplayName = "Gorbul",
		Rarity = "Epic",
		GosmaPerSecond = 400,
		Behavior = "Brutamontes",
		Rig = "Biped",
	},
	{
		Id = "Xyron",
		Order = 12,
		DisplayName = "Xyron",
		Rarity = "Epic",
		GosmaPerSecond = 500,
		Behavior = "Teleportador",
		Rig = "Biped",
	},
	{
		Id = "ReiQuasar",
		Order = 13,
		DisplayName = "Rei Quasar",
		Rarity = "Legendary",
		GosmaPerSecond = 2500,
		Behavior = "Flutuante",
		Rig = "Floater",
	},
	{
		Id = "Cerebrox",
		Order = 14,
		DisplayName = "Cerebrox",
		Rarity = "Legendary",
		GosmaPerSecond = 3500,
		Behavior = "Flutuante",
		Rig = "Floater",
	},
	{
		Id = "Abduktor",
		Order = 15,
		DisplayName = "Abduktor",
		Rarity = "Mythic",
		GosmaPerSecond = 18000,
		Behavior = "Flutuante",
		Rig = "Floater",
	},
	{
		Id = "Null",
		Order = 16,
		DisplayName = "Null",
		Rarity = "Secret",
		GosmaPerSecond = 200000,
		Behavior = "Teleportador",
		Rig = "Biped",
	},
}

local byId: { [string]: Species } = {}
for _, species in list do
	byId[species.Id] = table.freeze(species)
end

return table.freeze({
	List = table.freeze(list),
	ById = table.freeze(byId),
})
