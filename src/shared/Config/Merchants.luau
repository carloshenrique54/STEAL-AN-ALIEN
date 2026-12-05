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
	-- Fixo com estoque: a cada Seconds (contados no relógio, igual em todo servidor) cada jogador
	-- ganha a cota de novo.
	Restock: Restock?,
	-- Roupa do personagem na barraca (server/Npc/CatalogNpc): itens do catálogo, do próprio Roblox
	-- ou de criador verificado.
	Look: Look,
}

export type Look = {
	Skin: string,
	Under: string,
	Shirt: number,
	Pants: number,
	Hats: { number }?,
	Hair: { number }?,
	Face: { number }?,
	Scale: number?,
}

export type Restock = { Seconds: number, Quota: { [string]: number } }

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
			Look = {
				Skin = "#E0AC82",
				Under = "#6B5040",
				-- Camisa xadrez e jeans do Roblox, capacete de obra, óculos de inventor e bigode.
				Shirt = 398635081,
				Pants = 129458426,
				Hats = { 60066761 },
				Face = { 81708919, 987022351 },
				Scale = 1.1,
			},
		}),
		Spot = table.freeze({ Degrees = 67.5, Distance = 588 }),
	}),
	table.freeze({
		Merchant = merchant({
			Id = "Cometa",
			DisplayName = "Dona Cometa",
			Kind = "Baits",
			Pitch = "Iscas 20% mais baratas. O estoque volta a cada 30 minutos.",
			Color = "#00C8E0",
			Baits = { "Common", "Radioactive" },
			Discount = 0.2,
			Restock = table.freeze({
				Seconds = 30 * 60,
				Quota = table.freeze({ Common = 30, Radioactive = 10 }),
			}),
			Look = {
				Skin = "#BE8664",
				Under = "#2A2350",
				-- Conjunto galáxia (communication channel), cabelo rosa e óculos cibernéticos.
				Shirt = 139974295957421,
				Pants = 91145493409909,
				Hair = { 489173031 },
				Face = { 7466064529 },
				Scale = 1.05,
			},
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
		Look = {
			Skin = "#D4DCD6",
			Under = "#141416",
			-- Terno preto (idea.exe), cartola e máscara do Roblox.
			Shirt = 15514623949,
			Pants = 80017422934718,
			Hats = { 835066603 },
			Face = { 7466060125 },
			Scale = 1.15,
		},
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
		Look = {
			-- Pele de alienígena, conjunto galáxia e chapéu de mago celestial do Roblox.
			Skin = "#96FFBE",
			Under = "#5C2A96",
			Shirt = 139974295957421,
			Pants = 116058726183946,
			Hats = { 2226790407 },
			Scale = 1.15,
		},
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
