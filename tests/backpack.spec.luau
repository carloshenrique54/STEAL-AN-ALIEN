-- Mochila de Contenção: capacidade e descarga.

local Check = require("./lib/Check")
local Backpack = require("../src/shared/Logic/Backpack")
local BackpackConfig = require("../src/shared/Config/Backpack")

return function()
	local capacity = BackpackConfig.CapacityByLevel
	Check.that(Backpack.Capacity(capacity, 1) == 2, "nível 1: 2 aliens")
	Check.that(Backpack.Capacity(capacity, 2) == 4, "nível 2: 4 aliens")
	Check.that(Backpack.Capacity(capacity, 3) == 6, "nível 3: 6 aliens")
	Check.that(Backpack.Capacity(capacity, 0) == 2, "nível abaixo do mínimo usa o 1")
	Check.that(Backpack.Capacity(capacity, 99) == 6, "nível acima do máximo usa o último")

	local placements, remaining = Backpack.PlanUnload({ "a", "b" }, { 1, 2, 3 })
	Check.that(#placements == 2 and #remaining == 0, "cabem todos")
	Check.that(
		placements[1].AlienId == "a" and placements[1].Slot == 1,
		"primeiro vai para a primeira câmara livre"
	)
	Check.that(placements[2].AlienId == "b" and placements[2].Slot == 2, "segundo vai para a segunda")

	placements, remaining = Backpack.PlanUnload({ "a", "b", "c" }, { 4, 7 })
	Check.that(#placements == 2 and placements[2].Slot == 7, "usa as câmaras livres informadas")
	Check.that(#remaining == 1 and remaining[1] == "c", "o que não cabe fica na mochila")

	placements, remaining = Backpack.PlanUnload({ "a" }, {})
	Check.that(#placements == 0 and #remaining == 1, "sem câmara livre nada é colocado")

	placements, remaining = Backpack.PlanUnload({}, { 1 })
	Check.that(#placements == 0 and #remaining == 0, "mochila vazia")
end
