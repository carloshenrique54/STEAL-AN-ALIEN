-- Zonas e credenciais.

local Check = require("./lib/Check")
local Hunt = require("../src/shared/Config/Hunt")
local Shape = require("../src/shared/Logic/Shape")
local ZoneAccess = require("../src/shared/Logic/ZoneAccess")
local Zones = require("../src/shared/Config/Zones")

return function()
	local desert, canyon, crater = Zones.ById.Desert, Zones.ById.Canyon, Zones.ById.Crater

	Check.that(canyon.CredentialCost == 50_000, "Azul custa 50 mil (GDD)")
	Check.that(crater.CredentialCost == 2_000_000, "Vermelha custa 2 milhões (GDD)")
	Check.that(desert.CredentialCost == nil, "Deserto é livre")

	local total = 0
	for _, zone in Zones.List do
		total += zone.Spots
		if zone.CredentialCost then
			Check.that(zone.CredentialName ~= nil and zone.FenceColor ~= nil, `{zone.Id}: nome e cor`)
		end
		if zone.Requires then
			Check.that(Zones.ById[zone.Requires] ~= nil, `{zone.Id}: pré-requisito existe`)
		end
	end
	Check.that(total <= Hunt.MaxSpots, "esconderijos das zonas cabem no limite")

	local none = {}
	local blue = { Canyon = true }
	local all = { Canyon = true, Crater = true }

	Check.that(ZoneAccess.CanEnter(desert, none), "todos entram no deserto")
	Check.that(not ZoneAccess.CanEnter(canyon, none) and ZoneAccess.CanEnter(canyon, blue), "cânion")

	local function trespass(owned: { [string]: boolean }, radius: number): string?
		local zone = ZoneAccess.Trespass(Zones.List, owned, radius, function(of)
			return of.Outer.Radius
		end)
		return if zone then zone.Id else nil
	end
	Check.that(trespass(none, 400) == nil, "o Deserto é livre")
	Check.that(trespass(none, 200) == "Canyon", "no Cânion sem credencial")
	Check.that(trespass(none, 50) == "Canyon", "no meio, vale a cerca de fora")
	Check.that(trespass(blue, 200) == nil, "com a Azul anda no Cânion")
	Check.that(trespass(blue, 130) == nil, "entre as cercas é livre com a Azul")
	Check.that(trespass(blue, 100) == "Crater", "a Azul não abre a Cratera")
	Check.that(trespass(all, 0) == nil, "com as duas entra em tudo")

	-- Contornos irregulares.
	local circle = { Radius = 100 }
	Check.that(Shape.Radius(circle, 1.7) == 100, "sem ondas é um círculo")
	local star = { Radius = 100, Waves = { { Lobes = 4, Amplitude = 10, Degrees = 45 } } }
	Check.near(Shape.Radius(star, math.rad(45)), 110, "barriga no ângulo pedido")
	Check.near(Shape.Radius(star, math.rad(0)), 90, "cintura no meio")
	local low, high = Shape.Bounds(star)
	Check.that(math.abs(low - 90) < 0.01 and math.abs(high - 110) < 0.01, "menor e maior raio")
	Check.that(Shape.Depth(star, 50, 50) > 0 and Shape.Depth(star, 100, 0) < 0, "dentro e fora")
	local x, z = Shape.Point(star, math.rad(90), 5)
	Check.that(math.abs(math.sqrt(x * x + z * z) - 95) < 1e-6, "ponto do contorno afastado")

	local from, to = Shape.Band(circle, star)(math.rad(45))
	Check.that(from == 100 and math.abs(to - 110) < 1e-6, "faixa entre dois contornos")

	Check.that(ZoneAccess.PurchaseBlock(canyon, none) == nil, "pode comprar a Azul")
	Check.that(ZoneAccess.PurchaseBlock(canyon, blue) == "Owned", "já tem")
	Check.that(ZoneAccess.PurchaseBlock(crater, none) == "Requires", "Vermelha pede a Azul")
	Check.that(ZoneAccess.PurchaseBlock(crater, blue) == nil, "com a Azul pode comprar a Vermelha")
	Check.that(ZoneAccess.PurchaseBlock(desert, none) == "Free", "deserto não vende")
end
