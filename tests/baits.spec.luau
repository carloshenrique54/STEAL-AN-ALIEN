-- Iscas (sorteio com multiplicadores) e Detector.

local Check = require("./lib/Check")
local Baits = require("../src/shared/Config/Baits")
local Detector = require("../src/shared/Logic/Detector")
local DetectorConfig = require("../src/shared/Config/Detector")
local Gadgets = require("../src/shared/Config/Gadgets")
local Template = require("../src/server/Services/DataService/Template")
local Hunt = require("../src/shared/Config/Hunt")
local RarityRoll = require("../src/shared/Logic/RarityRoll")
local Rarities = require("../src/shared/Config/Rarities")

local SAMPLES = 100000

local function shares(maxOrder: number, multipliers: { [string]: number }): { [string]: number }
	local counts: { [string]: number } = {}
	for i = 1, SAMPLES do
		local id = RarityRoll.Roll(Rarities.List, maxOrder, (i - 0.5) / SAMPLES, multipliers)
		counts[id] = (counts[id] or 0) + 1
	end
	for id, count in counts do
		counts[id] = count / SAMPLES
	end
	return counts
end

-- Fração esperada de cada raridade para os multiplicadores dados (sem teto de zona).
local function expected(multipliers: { [string]: number }): { [string]: number }
	local total = 0
	local weights: { [string]: number } = {}
	for _, rarity in Rarities.List do
		local weight = rarity.Weight * (multipliers[rarity.Id] or 1)
		weights[rarity.Id] = weight
		total += weight
	end
	for id, weight in weights do
		weights[id] = weight / total
	end
	return weights
end

local function near(a: number?, b: number, tolerance: number, message: string)
	Check.that(a ~= nil and math.abs(a - b) <= tolerance, `{message} (obtido {a}, esperado {b})`)
end

return function()
	local topOrder = #Rarities.List
	local rareOrder = Rarities.ById.Rare.Order

	-- Merge: o override substitui, o resto vem da base, e a base não é alterada.
	local merged = RarityRoll.Merge({ Secret = 0, Rare = 1 }, { Secret = 100 })
	Check.that(merged.Secret == 100 and merged.Rare == 1, "override substitui só o que define")
	local base = { Secret = 0 }
	RarityRoll.Merge(base, { Secret = 5 })
	Check.that(base.Secret == 0, "Merge não altera a base")
	Check.that(RarityRoll.Merge(base, nil).Secret == 0, "sem override devolve a base")

	-- Sem isca: Secret nunca sai, o resto bate com a tabela.
	local none = RarityRoll.Merge(Baits.BaseMultipliers, Baits.ById.Common.Multipliers)
	local plain = shares(topOrder, none)
	Check.that(plain.Secret == nil, "sem isca nunca sai Secret")
	near(plain.Common, 60 / 99.99, 0.001, "sem isca: Common")

	-- Radioativa: Rare ou melhor com peso 2×, sem Secret.
	local radioactive = RarityRoll.Merge(Baits.BaseMultipliers, Baits.ById.Radioactive.Multipliers)
	local radShares = shares(topOrder, radioactive)
	local radExpected = expected(radioactive)
	near(radShares.Rare, radExpected.Rare, 0.001, "radioativa: Rare")
	near(radShares.Epic, radExpected.Epic, 0.001, "radioativa: Epic")
	Check.that(radShares.Secret == nil, "radioativa não libera Secret")
	Check.that(radShares.Rare > plain.Rare * 1.5, "radioativa aumenta bastante a chance de Rare")

	-- Cósmica: Epic ou melhor 3×, e uma pequena chance de Secret.
	local cosmic = RarityRoll.Merge(Baits.BaseMultipliers, Baits.ById.Cosmic.Multipliers)
	local cosShares = shares(topOrder, cosmic)
	local cosExpected = expected(cosmic)
	near(cosShares.Epic, cosExpected.Epic, 0.001, "cósmica: Epic")
	near(cosShares.Secret, cosExpected.Secret, 0.001, "cósmica: Secret")
	Check.that(
		(cosShares.Secret or 0) > 0 and (cosShares.Secret or 0) < 0.02,
		"Secret existe mas é pequeno (< 2%)"
	)
	Check.that(cosShares.Epic > plain.Epic * 2.5, "cósmica triplica Epic")

	-- O teto da zona continua valendo com isca: no Deserto nada passa de Rare.
	local desert = shares(rareOrder, cosmic)
	Check.that(
		desert.Epic == nil and desert.Legendary == nil and desert.Secret == nil,
		"isca não fura o teto da zona"
	)

	-- Config das iscas.
	Check.that(
		Baits.ById.Common.Price == 20 and Baits.ById.Common.FreeEverySeconds == 30,
		"Comum: 20, grátis a cada 30 s"
	)
	Check.that(Baits.ById.Radioactive.Price == 2000 and Baits.ById.Cosmic.Price == 250000, "preços do GDD")
	Check.that(Baits.ById.Radioactive.FreeEverySeconds == nil, "só a Comum é grátis")
	for index, bait in Baits.List do
		Check.that(bait.Order == index, `{bait.Id}: ordem`)
		Check.that(string.match(bait.Color, "^#%x%x%x%x%x%x$") ~= nil, `{bait.Id}: cor em hex`)
		for other = 1, index - 1 do
			Check.that(
				Baits.List[other].Color ~= bait.Color,
				`{bait.Id}: cor diferente de {Baits.List[other].Id}`
			)
		end
		if index > 1 then
			Check.that(bait.Price > Baits.List[index - 1].Price, `{bait.Id}: mais cara que a anterior`)
		end
		for rarityId in bait.Multipliers do
			Check.that(Rarities.ById[rarityId] ~= nil, `{bait.Id}: raridade {rarityId} existe`)
		end
	end
	Check.that(Hunt.BaitDelayMinSeconds < Hunt.BaitDelayMaxSeconds, "atraso da isca coerente")
	Check.that(Hunt.BaitReserveSeconds == 5, "reserva de 5 s do GDD")

	-- Detector.
	local ranges = DetectorConfig.RangeByLevel
	Check.that(Detector.Range(ranges, 1) == 30 and Detector.Range(ranges, 2) == 60, "alcance 30 e 60")
	Check.that(Detector.Range(ranges, 3) == 100 and Detector.Range(ranges, 9) == 100, "alcance 100 e teto")
	Check.that(Detector.Range(ranges, 0) == 30, "nível abaixo do mínimo")

	local slow, fast = DetectorConfig.SlowestBeepSeconds, DetectorConfig.FastestBeepSeconds
	Check.that(Detector.BeepInterval(31, 30, slow, fast) == nil, "fora do alcance não bipa")
	near(Detector.BeepInterval(30, 30, slow, fast), slow, 1e-9, "na borda: bipe lento")
	near(Detector.BeepInterval(0, 30, slow, fast), fast, 1e-9, "colado: bipe rápido")
	local far = Detector.BeepInterval(25, 30, slow, fast) :: number
	local close = Detector.BeepInterval(5, 30, slow, fast) :: number
	Check.that(close < far, "mais perto bipa mais rápido")
	Check.that(Detector.BeepInterval(5, 0, slow, fast) == nil, "alcance zero")

	near(Detector.Intensity(0, 30), 1, 1e-9, "intensidade máxima")
	near(Detector.Intensity(15, 30), 0.5, 1e-9, "intensidade média")
	near(Detector.Intensity(31, 30), 0, 1e-9, "intensidade zero fora do alcance")

	-- Radar de Bolso: item de compra única da loja, e o perfil novo começa sem ele.
	local radar = Gadgets.ById.Radar
	Check.that(radar ~= nil and radar.Price > 0, "radar à venda na loja")
	for _, gadget in Gadgets.List do
		Check.that(Gadgets.ById[gadget.Id] == gadget, `{gadget.Id}: id único`)
		Check.that(#gadget.Id <= 16, `{gadget.Id}: cabe no validador da remote`)
	end
	Check.that(next(Template.Create().Gadgets) == nil, "perfil novo sem aparelhos")

	-- Radar: a frente de quem olha fica em cima, a direita fica à direita.
	local ahead = Detector.RadarPoint(0, -15, 0, -1, 30) :: any
	near(ahead.X, 0, 1e-9, "radar: à frente, no meio")
	near(ahead.Y, 0.5, 1e-9, "radar: à frente, em cima")
	local right = Detector.RadarPoint(15, 0, 0, -1, 30) :: any
	near(right.X, 0.5, 1e-9, "radar: à direita")
	near(right.Y, 0, 1e-9, "radar: à direita, na linha do jogador")
	local turned = Detector.RadarPoint(15, 0, 3, 0, 30) :: any
	near(turned.X, 0, 1e-9, "radar gira com a câmera: leste vira frente")
	near(turned.Y, 0.5, 1e-9, "radar gira com a câmera: distância mantida")
	Check.that(Detector.RadarPoint(31, 0, 0, -1, 30) == nil, "radar: fora do alcance não aparece")
	Check.that(Detector.RadarPoint(10, 0, 0, 0, 30) ~= nil, "radar: câmera olhando para baixo")
	near(Detector.SweepGlow(right, math.pi / 2), 1, 1e-9, "radar: brilha quando a varredura passa")
	near(Detector.SweepGlow(right, math.pi * 1.5), 0.5, 1e-9, "radar: meia volta depois apaga pela metade")
end
