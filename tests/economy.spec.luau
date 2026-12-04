-- Upgrades de equipamento e valor/venda de aliens.

local Check = require("./lib/Check")
local Backpack = require("../src/shared/Config/Backpack")
local BaseLevels = require("../src/shared/Config/BaseLevels")
local BaseProgress = require("../src/shared/Logic/BaseProgress")
local Detector = require("../src/shared/Config/Detector")
local Economy = require("../src/shared/Config/Economy")
local Harpoon = require("../src/shared/Config/Harpoon")
local Rarities = require("../src/shared/Config/Rarities")
local Security = require("../src/shared/Config/Security")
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
		DoorLock = #Security.Door.LockSecondsByLevel,
		SealedChamber = #Security.Seal.SlotsByLevel,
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

	-- Níveis da base: só avança até o último nível do MVP, e as câmaras só crescem.
	local levels = BaseLevels.List
	Check.that(BaseProgress.Next(levels, 1).Level == 2, "do nível 1 vai ao 2")
	Check.that(BaseProgress.Next(levels, 2).Level == 3, "do nível 2 vai ao 3")
	Check.that(BaseProgress.Next(levels, 3) == nil, "nível 4 ainda não está no MVP")
	Check.that(BaseProgress.Next(levels, 0).Level == 2, "nível inválido vale 1")
	for index = 2, #levels do
		Check.that(levels[index].Chambers > levels[index - 1].Chambers, `nível {index}: mais câmaras`)
		Check.that(levels[index].Cost > levels[index - 1].Cost, `nível {index}: custo cresce`)
	end

	-- Valor e venda: Common produz 15 s de valor; vender paga 50%, arredondado para baixo.
	local common = Rarities.ById.Common.ValueSeconds
	local base = UpgradeLogic.BaseValue(Species.ById.Zorp.GosmaPerSecond, common)
	Check.that(base == 30, "Zorp: 2/s × 15 s = 30")
	Check.that(UpgradeLogic.SellValue(base, Economy.SellFraction) == 15, "vende por 50%")
	Check.that(UpgradeLogic.SellValue(31, 0.5) == 15, "arredonda para baixo")
	local mythic = UpgradeLogic.BaseValue(18000, Rarities.ById.Mythic.ValueSeconds)
	Check.that(mythic == 18000 * 480, "Mythic: 480 s de produção")
end
