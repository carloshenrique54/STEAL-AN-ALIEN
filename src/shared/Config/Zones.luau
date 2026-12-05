--!strict
-- Zonas de caçada (GDD seção 9): círculos concêntricos em volta do centro do mapa.
-- A Cratera fica no meio, o Cânion entre o centro e o anel de bases (raio 300, ver Plots)
-- e o Deserto fora do anel. MaxRarity: sorteio acima disso vira a própria MaxRarity.
-- Zona com CredentialCost é cercada: sem a credencial, ninguém entra no disco de raio
-- OuterRadius. Requires = credencial que precisa ser comprada antes.

export type Zone = {
	Id: string,
	DisplayName: string,
	InnerRadius: number,
	OuterRadius: number,
	MaxRarity: string,
	Active: boolean,
	-- Quantos esconderijos a zona mantém (a soma não passa de Hunt.MaxSpots).
	Spots: number,
	CredentialName: string?,
	CredentialCost: number?,
	Requires: string?,
	-- Cor da cerca (hex).
	FenceColor: string?,
}

local list: { Zone } = {
	{
		Id = "Desert",
		DisplayName = "Deserto Rachado",
		InnerRadius = 380,
		OuterRadius = 700,
		MaxRarity = "Rare",
		Active = true,
		Spots = 22,
	},
	{
		Id = "Canyon",
		DisplayName = "Cânion do Impacto",
		InnerRadius = 130,
		OuterRadius = 230,
		MaxRarity = "Legendary",
		Active = true,
		Spots = 12,
		CredentialName = "Credencial Azul",
		CredentialCost = 50_000,
		FenceColor = "#2E8BFF",
	},
	{
		Id = "Crater",
		DisplayName = "Cratera do OVNI",
		-- No meio está a nave cravada (Config/Map.Wreck).
		InnerRadius = 30,
		OuterRadius = 110,
		MaxRarity = "Secret",
		Active = true,
		Spots = 6,
		CredentialName = "Credencial Vermelha",
		CredentialCost = 2_000_000,
		Requires = "Canyon",
		FenceColor = "#FF3B4E",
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
