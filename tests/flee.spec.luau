-- Comportamentos de fuga.

local Check = require("./lib/Check")
local Config = require("../src/shared/Config/Flee")
local Flee = require("../src/shared/Logic/Flee")
local Species = require("../src/shared/Config/Species")

local BEHAVIORS = { "Dorminhoco", "Corredor", "Saltador", "Brutamontes", "Teleportador", "Flutuante" }

local function length(x, z)
	return math.sqrt(x * x + z * z)
end

-- Maior deslocamento horizontal e altura em 30 s.
local function extremes(behavior, seed)
	local farthest, highest = 0, 0
	for step = 0, 600 do
		local x, y, z = Flee.Offset(Config, behavior, seed, step * 0.05)
		farthest = math.max(farthest, length(x, z))
		highest = math.max(highest, y)
	end
	return farthest, highest
end

return function()
	do
		local motion = {
			Behavior = "Dorminhoco",
			Seed = 3,
			HomeX = 300,
			HomeY = 2,
			HomeZ = 0,
			Limits = function(): (number, number)
				return 100, 500
			end,
			Ground = function(x: number): number
				return x / 100
			end,
			EmergedAt = 0,
			ClaimedAt = nil,
		}
		local config = require("../src/shared/Config/Flee")
		local logic = require("../src/shared/Logic/Flee")
		local _, y = logic.Position(config, motion, 1)
		require("./lib/Check").near(y, 5, "o alien acompanha o relevo")
	end

	for _, species in Species.List do
		Check.that(table.find(BEHAVIORS, species.Behavior) ~= nil, `{species.Id}: comportamento conhecido`)
	end

	for _, behavior in BEHAVIORS do
		local x, y, z = Flee.Offset(Config, behavior, 123, 0)
		Check.that(length(x, z) < 1e-6 and math.abs(y) < 1e-6, `{behavior}: começa no ponto de saída`)
		local farthest = extremes(behavior, 123)
		Check.that(farthest <= 15, `{behavior}: não se afasta demais (cabe no alcance do Arpão)`)
	end

	Check.that(extremes("Dorminhoco", 5) == 0, "Dorminhoco não sai do lugar")
	Check.that(extremes("Corredor", 5) > 8, "Corredor corre longe")
	local _, jump = extremes("Saltador", 5)
	Check.that(jump > 9, "Saltador pula alto")
	local _, ground = Flee.Offset(Config, "Saltador", 5, Config.Saltador.HopSeconds + 0.2)
	Check.that(ground == 0, "e pousa entre os pulos")

	local interval = Config.Teleportador.TeleportSeconds
	local ax = Flee.Offset(Config, "Teleportador", 9, interval + 0.1)
	local bx = Flee.Offset(Config, "Teleportador", 9, interval * 2 - 0.1)
	local cx = Flee.Offset(Config, "Teleportador", 9, interval * 2 + 0.1)
	Check.that(ax == bx and cx ~= bx, "Teleportador fica parado e depois salta")
	Check.that(Flee.IsVanishing(Config, "Teleportador", interval + 0.05), "some ao reaparecer")
	Check.that(not Flee.IsVanishing(Config, "Teleportador", 0.05), "não some ao sair da rocha")
	Check.that(not Flee.IsVanishing(Config, "Corredor", interval), "só o Teleportador some")

	local x, z = Flee.ClampToRing(500, 0, 133, 227)
	Check.that(x == 227 and z == 0, "não passa da borda de fora")
	x, z = Flee.ClampToRing(0, 10, 133, 227)
	Check.that(x == 0 and math.abs(z - 133) < 1e-6, "nem da borda de dentro")

	local motion = {
		Behavior = "Flutuante",
		Seed = 77,
		HomeX = 226,
		HomeY = 1.5,
		HomeZ = 0,
		Limits = function()
			return 130, 230
		end,
		EmergedAt = 100,
		ClaimedAt = nil,
	}
	for step = 0, 100 do
		local px, _, pz = Flee.Position(Config, motion, 100 + step * 0.2)
		Check.that(length(px, pz) <= 227 + 1e-6, "alien fica dentro da zona")
	end
	motion.ClaimedAt = 103
	local x1, y1, z1 = Flee.Position(Config, motion, 103)
	local x2, y2, z2 = Flee.Position(Config, motion, 110)
	Check.that(x1 == x2 and z1 == z2, "arpoado para de se mover")
	Check.that(math.abs(y2 - y1 - Config.Flutuante.ClaimLift) < 1e-6, "Flutuante sobe ao ser arpoado")
	motion.Behavior = "Corredor"
	local _, y3 = Flee.Position(Config, motion, 110)
	Check.that(y3 == 1.5, "os outros não sobem")
end
