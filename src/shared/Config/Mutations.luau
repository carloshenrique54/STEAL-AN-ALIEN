--!strict
-- Mutações (GDD seção 6). Um alien tem no máximo 1 mutação no MVP; sem mutação = nil.
-- Weight = chance na Câmara de Mutação (soma 100).

export type MutationId = "Radioativo" | "Congelado" | "Sombrio" | "Dourado" | "Glitch" | "Gigante" | "Cosmico"

export type Mutation = {
	Id: MutationId,
	Order: number,
	DisplayName: string,
	Multiplier: number,
	Weight: number,
}

-- Chave usada no Catálogo para o estado "sem mutação".
local NORMAL_KEY = "Normal"

local list: { Mutation } = {
	{ Id = "Radioativo", Order = 1, DisplayName = "Radioativo", Multiplier = 1.5, Weight = 40 },
	{ Id = "Congelado", Order = 2, DisplayName = "Congelado", Multiplier = 2, Weight = 22 },
	{ Id = "Sombrio", Order = 3, DisplayName = "Sombrio", Multiplier = 2.5, Weight = 15 },
	{ Id = "Dourado", Order = 4, DisplayName = "Dourado", Multiplier = 3, Weight = 12 },
	{ Id = "Glitch", Order = 5, DisplayName = "Glitch", Multiplier = 4, Weight = 6 },
	{ Id = "Gigante", Order = 6, DisplayName = "Gigante", Multiplier = 5, Weight = 4 },
	{ Id = "Cosmico", Order = 7, DisplayName = "Cósmico", Multiplier = 8, Weight = 1 },
}

local byId: { [string]: Mutation } = {}
for _, mutation in list do
	byId[mutation.Id] = table.freeze(mutation)
end

return table.freeze({
	NormalKey = NORMAL_KEY,
	List = table.freeze(list),
	ById = table.freeze(byId),
})
