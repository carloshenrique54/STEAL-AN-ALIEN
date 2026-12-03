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

	-- Com a capacidade máxima as bolinhas ficam dentro do tanque e não se sobrepõem.
	local tank = BackpackConfig.Tank
	local largest = capacity[#capacity]
	local seen = {}
	for index = 1, largest do
		local x, y = Backpack.BallOffset(index, largest, tank.Columns, tank.BallStep)
		Check.that(
			math.abs(x) + tank.BallSize / 2 <= tank.Width / 2
				and math.abs(y) + tank.BallSize / 2 <= tank.Height / 2,
			`bolinha {index} dentro do tanque ({x}, {y})`
		)
		local key = `{x}|{y}`
		Check.that(not seen[key], `bolinha {index} em lugar próprio`)
		seen[key] = true
	end
	Check.that(tank.BallStep >= tank.BallSize, "bolinhas não se sobrepõem")

	Check.that(Backpack.Weakest({}) == nil, "sem câmaras ocupadas não há mais fraco")
	local weakest = Backpack.Weakest({
		{ AlienId = "1", GosmaPerSecond = 5 },
		{ AlienId = "2", GosmaPerSecond = 2 },
		{ AlienId = "3", GosmaPerSecond = 2 },
	})
	Check.that(weakest ~= nil and weakest.AlienId == "2", "troca pelo que menos produz")
end
