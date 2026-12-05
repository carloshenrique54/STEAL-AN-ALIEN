--!strict
-- Cartinha de cada espécie (a mesma que o index vai mostrar). Só a ilustração é imagem; moldura e
-- textos são montados no jogo. Image vazio: a carta sai sem desenho.

export type Card = {
	Image: string,
	Family: string,
	Description: string,
}

local BySpecies: { [string]: Card } = {
	Zorp = {
		-- assets/aliens/zorp_carta.png
		Image = "rbxassetid://138453398981749",
		Family = "Gelatinoso",
		Description = "Bolinha de gelatina que vive cochilando debaixo da areia. "
			.. "Sopra uma bolha enquanto sonha e, se o barulho a acorda, se enterra de novo.",
	},
}

return table.freeze(BySpecies)
