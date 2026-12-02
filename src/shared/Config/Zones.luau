--!strict
-- Zonas de caçada (GDD seção 9): círculos concêntricos em volta do centro do mapa.
-- A Cratera fica no meio, o Cânion entre o centro e o anel de bases (raio 300, ver Plots)
-- e o Deserto fora do anel. MaxRarity: sorteio acima disso vira a própria MaxRarity.
-- Active = false: zona definida, mas ainda sem esconderijos (precisa da cerca e das
-- credenciais da Etapa 5).

export type Zone = {
	Id: string,
	DisplayName: string,
	InnerRadius: number,
	OuterRadius: number,
	MaxRarity: string,
	Active: boolean,
}

local list: { Zone } = {
	{
		Id = "Desert",
		DisplayName = "Deserto Rachado",
		InnerRadius = 380,
		OuterRadius = 700,
		MaxRarity = "Rare",
		Active = true,
	},
	{
		Id = "Canyon",
		DisplayName = "Cânion do Impacto",
		InnerRadius = 130,
		OuterRadius = 230,
		MaxRarity = "Legendary",
		Active = false,
	},
	{
		Id = "Crater",
		DisplayName = "Cratera do OVNI",
		InnerRadius = 0,
		OuterRadius = 110,
		MaxRarity = "Secret",
		Active = false,
	},
}

local byId: { [string]: Zone } = {}
for _, zone in list do
	byId[zone.Id] = table.freeze(zone)
end

return table.freeze({
	List = table.freeze(list),
	ById = table.freeze(byId),
})
