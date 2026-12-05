--!strict
-- Mercadores do mapa: dois fixos, entre as bases, e os especiais que aparecem de tempos em tempos.
-- Tudo em Gosma. Segundos, studs e ângulos em graus a partir do centro do mapa; valores
-- preliminares.
-- Kind: "Buyer" compra qualquer alien da mochila; "Collector" só as espécies procuradas na
-- visita; "Baits" vende iscas com desconto.

export type Merchant = {
	Id: string,
	DisplayName: string,
	Kind: "Buyer" | "Collector" | "Baits",
	-- Frase da janela e da placa.
	Pitch: string,
	-- Cor da barraca e do facho (hex).
	Color: string,
	-- Buyer e Collector: multiplica o valor de venda.
	Bonus: number?,
	-- Collector: quantas espécies procura e a maior raridade que pode procurar.
	WantedCount: number?,
	WantedMaxRarity: string?,
	-- Baits: o que vende, o desconto e o máximo por jogador em cada visita (sem entrada = livre).
	Baits: { string }?,
	Discount: number?,
	PerVisit: { [string]: number }?,
}

export type Spot = { Degrees: number, Distance: number }

local function merchant(spec: Merchant): Merchant
	if spec.Baits then
		table.freeze(spec.Baits)
	end
	if spec.PerVisit then
		table.freeze(spec.PerVisit)
	end
	return table.freeze(spec)
end

local fixed = {
	table.freeze({
		Merchant = merchant({
			Id = "Sucateiro",
			DisplayName = "Zé Sucata",
			Kind = "Buyer",
			Pitch = "Compro da mochila e pago 30% a mais.",
			Color = "#FF9F1C",
			Bonus = 1.3,
		}),
		Spot = table.freeze({ Degrees = 67.5, Distance = 588 }),
	}),
	table.freeze({
		Merchant = merchant({
			Id = "Cometa",
			DisplayName = "Dona Cometa",
			Kind = "Baits",
			Pitch = "Iscas 20% mais baratas que na loja.",
			Color = "#00C8E0",
			Baits = { "Common", "Radioactive" },
			Discount = 0.2,
		}),
		Spot = table.freeze({ Degrees = 247.5, Distance = 588 }),
	}),
}

local special: { Merchant } = {
	merchant({
		Id = "Colecionador",
		DisplayName = "Colecionador Misterioso",
		Kind = "Collector",
		Pitch = "Pago 2,5x pelos aliens que procuro hoje.",
		Color = "#39E58C",
		Bonus = 2.5,
		WantedCount = 3,
		WantedMaxRarity = "Epic",
	}),
	merchant({
		Id = "Cosmico",
		DisplayName = "Mercador Cósmico",
		Kind = "Baits",
		Pitch = "Isca Cósmica com 30% de desconto, só nesta visita.",
		Color = "#B14DFF",
		Baits = { "Cosmic", "Radioactive" },
		Discount = 0.3,
		PerVisit = { Cosmic = 3, Radioactive = 20 },
	}),
}

local byId: { [string]: Merchant } = {}
for _, entry in fixed do
	byId[entry.Merchant.Id] = entry.Merchant
end
for _, entry in special do
	byId[entry.Id] = entry
end

return table.freeze({
	Fixed = table.freeze(fixed),
	-- Os especiais se revezam nesta ordem.
	Special = table.freeze(special),
	ById = table.freeze(byId),
	-- Onde um especial pode montar a barraca.
	SpecialSpots = table.freeze({
		table.freeze({ Degrees = 157.5, Distance = 588 }),
		table.freeze({ Degrees = 337.5, Distance = 588 }),
	}),
	Visit = table.freeze({
		-- Primeiro especial depois que o servidor abre.
		FirstSeconds = 4 * 60,
		-- Intervalo entre a saída de um e a chegada do próximo.
		GapMinSeconds = 6 * 60,
		GapMaxSeconds = 8 * 60,
		StaySeconds = 3 * 60,
		-- Aviso de que está indo embora.
		LeavingSeconds = 30,
	}),
	-- Distância máxima aceita pelo servidor até a barraca.
	Reach = 18,
	PromptDistance = 11,
})
