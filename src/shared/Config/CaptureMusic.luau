--!strict
-- Músicas da captura (APM Music, gratuitas da Creator Store). Os bipes tocam em todas.

export type Option = { Name: string, Id: string? }

local options: { Option } = {
	{ Name = "fanfarra (atual)", Id = "rbxassetid://9038314491" },
	{ Name = "resposta certa, de programa de TV", Id = "rbxassetid://1839997962" },
	{ Name = "sinos espaciais", Id = "rbxassetid://1839901334" },
	{ Name = "vinheta curta", Id = "rbxassetid://1847254794" },
	{ Name = "só os bipes", Id = nil },
}

return table.freeze({
	Chosen = 1,
	Options = options,
})
