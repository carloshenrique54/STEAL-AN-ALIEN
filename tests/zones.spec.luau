-- Zonas e credenciais.

local Check = require("./lib/Check")
local Hunt = require("../src/shared/Config/Hunt")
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

	Check.that(ZoneAccess.BlockingRadius(Zones.List, none, 300) == nil, "anel das bases é livre")
	Check.that(ZoneAccess.BlockingRadius(Zones.List, none, 200) == 230, "barrado no cânion")
	Check.that(ZoneAccess.BlockingRadius(Zones.List, none, 50) == 230, "no meio, vale a cerca de fora")
	Check.that(ZoneAccess.BlockingRadius(Zones.List, blue, 200) == nil, "com a Azul anda no cânion")
	Check.that(ZoneAccess.BlockingRadius(Zones.List, blue, 120) == nil, "entre as cercas é livre com a Azul")
	Check.that(ZoneAccess.BlockingRadius(Zones.List, blue, 100) == 110, "Azul não entra na cratera")
	Check.that(ZoneAccess.BlockingRadius(Zones.List, all, 0) == nil, "com as duas entra em tudo")

	local x, z = ZoneAccess.PushOut(100, 0, 230, 4)
	Check.that(math.abs(x - 234) < 1e-6 and math.abs(z) < 1e-6, "empurra para fora na mesma direção")
	x, z = ZoneAccess.PushOut(-30, 40, 110, 4)
	Check.that(math.abs(math.sqrt(x * x + z * z) - 114) < 1e-6 and x < 0 and z > 0, "diagonal")
	x, z = ZoneAccess.PushOut(0, 0, 110, 4)
	Check.that(math.abs(x - 114) < 1e-6, "no centro exato escolhe uma direção")

	Check.that(ZoneAccess.PurchaseBlock(canyon, none) == nil, "pode comprar a Azul")
	Check.that(ZoneAccess.PurchaseBlock(canyon, blue) == "Owned", "já tem")
	Check.that(ZoneAccess.PurchaseBlock(crater, none) == "Requires", "Vermelha pede a Azul")
	Check.that(ZoneAccess.PurchaseBlock(crater, blue) == nil, "com a Azul pode comprar a Vermelha")
	Check.that(ZoneAccess.PurchaseBlock(desert, none) == "Free", "deserto não vende")
end
