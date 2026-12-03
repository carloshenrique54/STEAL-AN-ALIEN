-- Upgrades de equipamento e valor/venda de aliens.

local Check = require("./lib/Check")
local Backpack = require("../src/shared/Config/Backpack")
local Detector = require("../src/shared/Config/Detector")
local Economy = require("../src/shared/Config/Economy")
local Harpoon = require("../src/shared/Config/Harpoon")
local Rarities = require("../src/shared/Config/Rarities")
local Species = require("../src/shared/Config/Species")
local Upgrades = require("../src/shared/Config/Upgrades")
local UpgradeLogic = require("../src/shared/Logic/Upgrades")

return function()
	-- Cada equipamento tem um custo por nível acima do 1º, crescente, e a Config de efeito
	-- tem exatamente um valor por nível.
	local effectLevels: { [string]: number } = {
		Harpoon = #Harpoon.PowerByLevel,
		Detector = #Detector.RangeByLevel,
		Backpack = #Backpack.CapacityByLevel,
	}
	for _, kind in Upgrades.List do
		Check.that(
			UpgradeLogic.MaxLevel(kind.Costs) == effectLevels[kind.Id],
			`{kind.Id}: níveis de custo e de efeito batem`
		)
		for i = 2, #kind.Costs do
			Check.that(kind.Costs[i] > kind.Costs[i - 1], `{kind.Id}: custo cresce`)
		end
		Check.that(Upgrades.ById[kind.Id] == kind, `{kind.Id}: índice por id`)
	end

	local costs = Upgrades.ById.Harpoon.Costs
	Check.that(UpgradeLogic.NextCost(costs, 1) == 8000, "nível 1 → 2 custa 8 mil")
	Check.that(UpgradeLogic.NextCost(costs, 2) == 400000, "nível 2 → 3 custa 400 mil")
	Check.that(UpgradeLogic.NextCost(costs, 3) == nil, "no máximo não há próximo custo")
	Check.that(UpgradeLogic.NextCost(costs, 0) == 8000, "nível inválido vale 1")

	-- Valor e venda: Common produz 15 s de valor; vender paga 50%, arredondado para baixo.
	local common = Rarities.ById.Common.ValueSeconds
	local base = UpgradeLogic.BaseValue(Species.ById.Zorp.GosmaPerSecond, common)
	Check.that(base == 30, "Zorp: 2/s × 15 s = 30")
	Check.that(UpgradeLogic.SellValue(base, Economy.SellFraction) == 15, "vende por 50%")
	Check.that(UpgradeLogic.SellValue(31, 0.5) == 15, "arredonda para baixo")
	local mythic = UpgradeLogic.BaseValue(18000, Rarities.ById.Mythic.ValueSeconds)
	Check.that(mythic == 18000 * 480, "Mythic: 480 s de produção")
end
