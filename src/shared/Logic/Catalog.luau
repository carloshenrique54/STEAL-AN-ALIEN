--!strict
-- Catálogo de Espécies (GDD seção 13): cada espécie tem um estado normal e um por mutação. O
-- perfil guarda { [espécie] = { [estado] = true } }; ao cliente vai um número por espécie, com
-- um bit por estado. Lógica pura, testada no Lune.

export type Data = { [string]: { [string]: boolean } }

local Catalog = {}

-- Marca um estado como descoberto. Devolve true se era novidade.
function Catalog.Register(data: Data, speciesId: string, state: string): boolean
	local entry = data[speciesId] or {}
	if entry[state] then
		return false
	end
	entry[state] = true
	data[speciesId] = entry
	return true
end

-- `states` é a ordem fixa das colunas.
function Catalog.Mask(entry: { [string]: boolean }?, states: { string }): number
	local mask = 0
	if entry then
		for index, state in states do
			if entry[state] then
				mask += 2 ^ (index - 1)
			end
		end
	end
	return mask
end

function Catalog.Has(mask: number, index: number): boolean
	return mask // 2 ^ (index - 1) % 2 == 1
end

function Catalog.Count(mask: number, states: number): number
	local count = 0
	for index = 1, states do
		if Catalog.Has(mask, index) then
			count += 1
		end
	end
	return count
end

return Catalog
