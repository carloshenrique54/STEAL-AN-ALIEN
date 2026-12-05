--!strict
-- Teleporte pelos botões da tela: para a própria base e para os mercadores fixos
-- (Config/Merchants). Destino com Id = "Base" é a base; os outros são ids de mercador.

export type Destination = {
	Id: string,
	Label: string,
	Icon: string,
	-- Cor do botão (hex).
	Color: string,
}

local list: { Destination } = {
	table.freeze({ Id = "Base", Label = "BASE", Icon = "Flask", Color = "#5CE1E6" }),
	table.freeze({ Id = "Sucateiro", Label = "SUCATA", Icon = "Bag", Color = "#FF9F1C" }),
	table.freeze({ Id = "Cometa", Label = "COMETA", Icon = "Drop", Color = "#7FD8F0" }),
}

return table.freeze({
	List = table.freeze(list),
	CooldownSeconds = 5,
	-- A quantos studs da barraca, do lado do centro do mapa, o jogador aparece.
	StallDistance = 9,
})
