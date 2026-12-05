-- Caçada: sorteio de raridade, posição dos esconderijos, zonas, limite de frequência e validadores.

local Check = require("./lib/Check")
local Hunt = require("../src/shared/Config/Hunt")
local Plots = require("../src/shared/Config/Plots")
local Rarities = require("../src/shared/Config/Rarities")
local Species = require("../src/shared/Config/Species")
local Zones = require("../src/shared/Config/Zones")
local BaseLayout = require("../src/shared/Logic/BaseLayout")
local Shape = require("../src/shared/Logic/Shape")
local RarityRoll = require("../src/shared/Logic/RarityRoll")
local RateLimit = require("../src/shared/Logic/RateLimit")
local SpotPlacement = require("../src/shared/Logic/SpotPlacement")
local Validators = require("../src/shared/Net/Validators")

local SAMPLES = 100000

-- Fração de cada raridade com números "aleatórios" distribuídos de forma exata em [0, 1).
local function shares(maxOrder: number, multipliers: { [string]: number }?): { [string]: number }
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

local function near(a: number?, b: number, tolerance: number, message: string)
	Check.that(a ~= nil and math.abs(a - b) <= tolerance, `{message} (obtido {a}, esperado {b})`)
end

return function()
	-- Raridade: Cratera com todas as raridades liberadas bate com a tabela do GDD.
	local all = shares(7)
	near(all.Common, 0.60, 0.001, "Common 60%")
	near(all.Uncommon, 0.25, 0.001, "Uncommon 25%")
	near(all.Rare, 0.10, 0.001, "Rare 10%")
	near(all.Epic, 0.04, 0.001, "Epic 4%")

	-- Deserto: acima de Rare vira Rare (10 + 4 + 0,9 + 0,09 + 0,01 = 15%).
	local rareOrder = Rarities.ById.Rare.Order
	local desert = shares(rareOrder)
	near(desert.Common, 0.60, 0.001, "Deserto: Common 60%")
	near(desert.Rare, 0.15, 0.001, "Deserto: Rare absorve o que passava do teto")
	Check.that(
		desert.Epic == nil and desert.Legendary == nil and desert.Mythic == nil,
		"Deserto nunca passa de Rare"
	)
	Check.that(desert.Secret == nil, "Deserto nunca sorteia Secret")

	-- Multiplicador (iscas): dobrar o peso de Rare+ muda a proporção, e a soma continua 100%.
	local boosted = shares(7, { Rare = 2, Epic = 2, Legendary = 2, Mythic = 2, Secret = 2 })
	local total = 60 + 25 + 2 * 15
	near(boosted.Common, 60 / total, 0.001, "isca: Common cai")
	near(boosted.Rare, 20 / total, 0.001, "isca: Rare dobra o peso")

	-- Extremos do número aleatório não quebram.
	Check.that(RarityRoll.Roll(Rarities.List, 7, 0, nil) == "Common", "random 0 → Common")
	Check.that(RarityRoll.Roll(Rarities.List, 7, 0.999999999, nil) == "Secret", "random ~1 → Secret")

	-- Toda raridade tem pelo menos uma espécie (senão o sorteio não teria o que soltar).
	for _, rarity in Rarities.List do
		local found = false
		for _, species in Species.List do
			if species.Rarity == rarity.Id then
				found = true
			end
		end
		Check.that(found, `{rarity.Id} tem espécie`)
	end

	-- Posição dos esconderijos.
	local inner, outer = 380, 700
	local inside = true
	local half = 0
	local count = 0
	local half_radius = math.sqrt((inner * inner + outer * outer) / 2)
	for i = 1, 200 do
		for j = 1, 50 do
			local p = SpotPlacement.RandomPointInAnnulus(inner, outer, (i - 0.5) / 200, (j - 0.5) / 50)
			local r = math.sqrt(p.X * p.X + p.Z * p.Z)
			if r < inner - 1e-6 or r > outer + 1e-6 then
				inside = false
			end
			count += 1
			if r <= half_radius then
				half += 1
			end
		end
	end
	Check.that(inside, "pontos dentro da coroa")
	near(half / count, 0.5, 0.01, "distribuição uniforme por área")

	local points = { { X = 0, Z = 0 } }
	Check.that(not SpotPlacement.IsFarEnough(points, { X = 10, Z = 0 }, 30), "perto demais é recusado")
	Check.that(SpotPlacement.IsFarEnough(points, { X = 30, Z = 0 }, 30), "na distância mínima é aceito")
	Check.that(SpotPlacement.IsFarEnough({}, { X = 0, Z = 0 }, 30), "sem outros pontos, sempre aceito")

	local dune = { { X = 100, Z = 0, A = 40, B = 10, Yaw = math.pi / 2 } }
	Check.that(not SpotPlacement.IsClear(dune, { X = 100, Z = 35 }), "no comprimento da duna é recusado")
	Check.that(SpotPlacement.IsClear(dune, { X = 135, Z = 0 }), "ao lado da duna é aceito")
	Check.that(SpotPlacement.IsClear({}, { X = 0, Z = 0 }), "sem áreas reservadas, sempre livre")

	-- Zonas e parâmetros.
	for _, zone in Zones.List do
		Check.that(Rarities.ById[zone.MaxRarity] ~= nil, `{zone.Id}: MaxRarity existe`)
		local coherent, clear = true, true
		for step = 0, 719 do
			local angle = step / 720 * 2 * math.pi
			local from, to = Shape.Radius(zone.Inner, angle), Shape.Radius(zone.Outer, angle)
			if to - from < 60 and zone.Id ~= "Desert" then
				coherent = false
			elseif zone.Id == "Desert" and to - from < 120 then
				coherent = false
			end
			-- Nenhum ponto da zona dentro de um terreno.
			for radius = from, to, 4 do
				local x, z = math.cos(angle) * radius, math.sin(angle) * radius
				for index = 1, Plots.Count do
					local center = BaseLayout.PlotPosition(index, Plots.Count, Plots.RingRadius)
					local facing = (index - 1) / Plots.Count * 2 * math.pi
					local dx, dz = x - center.X, z - center.Z
					local out = dx * math.cos(facing) + dz * math.sin(facing)
					local side = dz * math.cos(facing) - dx * math.sin(facing)
					if math.abs(out) < Plots.Size / 2 + 6 and math.abs(side) < Plots.Size / 2 + 6 then
						clear = false
					end
				end
			end
		end
		Check.that(coherent, `{zone.Id}: larga o bastante em toda a volta`)
		Check.that(clear, `{zone.Id}: não invade nenhum terreno`)
	end
	Check.that(Hunt.MaxOutside <= Hunt.MaxSpots, "aliens fora ≤ esconderijos")
	Check.that(Hunt.MaxSpots == 40 and Hunt.MaxOutside == 15, "valores do GDD (40 esconderijos, 15 fora)")

	-- Só parte das rochas esconde um alien.
	Check.that(SpotPlacement.OccupiedQuota(22, 0.6) == 13, "Deserto: 13 de 22 rochas com alien")
	Check.that(SpotPlacement.OccupiedQuota(1, 0.1) == 1, "zona com rocha tem ao menos um alien")
	Check.that(SpotPlacement.OccupiedQuota(0, 0.6) == 0, "sem rocha, sem alien")
	Check.that(SpotPlacement.OccupiedQuota(5, 2) == 5, "nunca mais aliens que rochas")
	local occupied = 0
	for _, zone in Zones.List do
		if zone.Active then
			local quota = SpotPlacement.OccupiedQuota(zone.Spots, Hunt.OccupiedFraction)
			Check.that(quota < zone.Spots, `{zone.Id}: sobra rocha vazia`)
			occupied += quota
		end
	end
	Check.that(occupied >= Hunt.MaxOutside, "há rochas com alien para encher o mapa")

	-- Limite de frequência.
	local limiter = RateLimit.new(2)
	Check.that(limiter:Allow("a", 0), "1ª passa")
	Check.that(limiter:Allow("a", 0), "2ª passa (burst)")
	Check.that(not limiter:Allow("a", 0), "3ª imediata é barrada")
	Check.that(limiter:Allow("b", 0), "outra chave não é afetada")
	Check.that(limiter:Allow("a", 0.6), "recarrega com o tempo")
	Check.that(not limiter:Allow("a", 0.6), "mas só uma ficha")
	limiter:Remove("a")
	Check.that(limiter:Allow("a", 0.6), "Remove zera a chave")

	-- Validadores.
	Check.that(Validators.String(5)("abc"), "string curta")
	Check.that(not Validators.String(5)("abcdef"), "string longa demais")
	Check.that(not Validators.String(5)(1), "não é string")
	Check.that(Validators.Number(1.5), "número")
	Check.that(not Validators.Number(0 / 0), "NaN recusado")
	Check.that(not Validators.Number(math.huge), "infinito recusado")
	Check.that(not Validators.Number("1"), "string não é número")
	Check.that(Validators.Integer(1, 10)(5), "inteiro no intervalo")
	Check.that(not Validators.Integer(1, 10)(5.5), "fracionário recusado")
	Check.that(not Validators.Integer(1, 10)(11), "fora do intervalo")
	Check.that(Validators.Boolean(true) and not Validators.Boolean(1), "booleano")
end
