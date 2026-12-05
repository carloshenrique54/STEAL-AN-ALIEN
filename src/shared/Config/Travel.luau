--!strict
-- Teleporte pelos botões da tela: para a própria base e para os mercadores fixos
-- (Config/Merchants). Destino com Id = "Base" é a base; os outros são ids de mercador.

export type Destination = {
	Id: string,
	Label: string,
	-- A linha pequena do botão (teclado e mouse).
	Detail: string,
	Icon: string,
	-- Cor do botão (hex).
	Color: string,
}

local list: { Destination } = {
	table.freeze({
		Id = "Base",
		Label = "BASE",
		Detail = "Meu laboratório",
		Icon = "Home",
		Color = "#2FB8C6",
	}),
	table.freeze({
		Id = "Sucateiro",
		Label = "SUCATA",
		Detail = "Vender aliens",
		Icon = "Coin",
		Color = "#E8860C",
	}),
	table.freeze({
		Id = "Cometa",
		Label = "COMETA",
		Detail = "Comprar iscas",
		Icon = "Comet",
		Color = "#7A5CF0",
	}),
}

return table.freeze({
	List = table.freeze(list),
	CooldownSeconds = 5,
	-- A quantos studs da barraca, do lado do centro do mapa, o jogador aparece.
	StallDistance = 9,
})
