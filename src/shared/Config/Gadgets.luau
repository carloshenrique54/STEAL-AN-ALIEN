--!strict
-- Aparelhos vendidos na LOJA: compra única, paga em Gosma, guardada no perfil.

export type Gadget = {
	Id: string,
	DisplayName: string,
	Price: number,
	Description: string,
}

local list: { Gadget } = {
	{
		Id = "Radar",
		DisplayName = "Radar de Bolso",
		Price = 3000,
		Description = "Mostra onde está o sinal",
	},
}

local byId: { [string]: Gadget } = {}
for _, gadget in list do
	byId[gadget.Id] = table.freeze(gadget)
end

return table.freeze({
	List = table.freeze(list),
	ById = table.freeze(byId),
})
