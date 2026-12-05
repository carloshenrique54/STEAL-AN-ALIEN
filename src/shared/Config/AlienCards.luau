--!strict
-- Cartinha de cada espécie (a mesma que o Catálogo mostra). Só a ilustração é imagem; moldura e
-- textos são montados no jogo. Image vazio: a carta mostra o modelo 3D.

export type Card = {
	Image: string,
	Family: string,
	Description: string,
	-- Um trecho da descrição que a carta destaca.
	Highlight: string?,
}

local function card(family: string, description: string, image: string?, highlight: string?): Card
	return table.freeze({
		Image = image or "",
		Family = family,
		Description = description,
		Highlight = highlight,
	})
end

local BySpecies: { [string]: Card } = {
	Zorp = card(
		"Gelatinoso",
		"Bolinha de gelatina que vive cochilando debaixo da areia. "
			.. "Sopra uma bolha enquanto sonha e, se o barulho a acorda, se enterra de novo.",
		-- assets/aliens/zorp_carta.png
		"rbxassetid://138453398981749",
		"bolha"
	),
	Ozzo = card(
		"Quadrúpede",
		"Corre em disparada atrás de qualquer coisa que se mexa, inclusive o próprio rabo."
	),
	Blib = card("Inseto", "Zumbe sem parar e pula de duna em duna. Ninguém nunca viu um Blib quieto."),
	Pipoco = card("Gelatinoso", "Quica como pipoca na panela. Quanto mais quente a areia, mais alto vai."),
	Glub = card(
		"Bípede",
		"Anda devagar e dorme em pé. Acredita que todo laboratório é um bom lugar para a soneca."
	),
	FritzAntena = card(
		"Bípede",
		"Jura que capta rádio do planeta natal. Pula toda vez que toca a música favorita."
	),
	MimiTentaculo = card(
		"Tentacular",
		"Pequena, veloz e curiosa. Já pegou mais ferramentas de cientista do que devolveu."
	),
	Glorbo = card(
		"Grandalhão",
		"Punhos enormes e paciência minúscula. Puxa o cabo só para mostrar quem manda."
	),
	Bonk = card("Grandalhão", "Cumprimenta todo mundo com um tranco. Não é maldade, é entusiasmo."),
	Sputnik = card(
		"Flutuante",
		"Dá voltas em torno de si mesmo desde que saiu de órbita. Ainda está procurando o caminho."
	),
	Gorbul = card(
		"Grandalhão",
		"O peso-pesado do deserto. Dizem que a cratera ficou maior depois que ele pisou lá."
	),
	Xyron = card("Espectral", "Aparece onde você não está olhando. Se piscar, já foi."),
	ReiQuasar = card("Flutuante", "Brilha como quem manda no céu, e exige uma câmara à altura."),
	Cerebrox = card(
		"Tentacular",
		"Pensa três jogadas à frente. Provavelmente já sabe como vai fugir do seu laboratório."
	),
	Abduktor = card("Flutuante", "Veio abduzir alguém e acabou abduzido. Não gosta de falar sobre isso."),
	Null = card(
		"Espectral",
		"Nenhum registro, nenhuma explicação. Os sensores só mostram um vazio que olha de volta."
	),
}

return table.freeze(BySpecies)
