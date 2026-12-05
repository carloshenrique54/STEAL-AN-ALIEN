-- Primeira experiência e meta: passos do tutorial, mutação grátis, ganhos offline, Catálogo e o
-- caminho da seta.

local Check = require("./lib/Check")
local Economy = require("../src/shared/Config/Economy")
local Harpoon = require("../src/shared/Config/Harpoon")
local MinigameConfig = require("../src/shared/Config/Minigames")
local Minigames = require("../src/shared/Logic/Minigames")
local Mutations = require("../src/shared/Config/Mutations")
local Plots = require("../src/shared/Config/Plots")
local Species = require("../src/shared/Config/Species")
local Config = require("../src/shared/Config/Tutorial")
local Zones = require("../src/shared/Config/Zones")
local BaseLayout = require("../src/shared/Logic/BaseLayout")
local Catalog = require("../src/shared/Logic/Catalog")
local Guide = require("../src/shared/Logic/Guide")
local Offline = require("../src/shared/Logic/Offline")
local Tutorial = require("../src/shared/Logic/Tutorial")

return function()
	-- Config conforme o GDD.
	local first = Species.ById[Config.FirstSpecies]
	local runner = Species.ById[Config.RunnerSpecies]
	Check.that(first.Rarity == "Common" and first.Behavior == "Dorminhoco", "o primeiro é o Zorp sonolento")
	Check.that(
		runner.Rarity == "Uncommon" and runner.Behavior == "Corredor",
		"o segundo é um Uncommon corredor"
	)
	local desert = Zones.ById.Desert
	Check.that(
		Config.MoundRadius > desert.Inner.Radius + 30 and Config.MoundRadius < desert.Outer.Radius - 45,
		"montinhos no Deserto"
	)
	Check.that(
		Config.MoundRadius < Plots.RingRadius - Plots.Size / 2 - 40,
		"montinhos na frente dos terrenos"
	)
	Check.that(Config.MutationUnlockSeconds == 300, "mutação grátis aos 5 min")
	Check.that(Mutations.ById[Config.FreeMutation].Id == "Radioativo", "a grátis é Radioativo")
	Check.that(Economy.OfflineEarningsFraction == 0.5, "offline rende 50%")
	Check.that(Economy.OfflineEarningsCapSeconds == 4 * 3600, "offline limitado a 4 h")

	-- Passos.
	Check.that(Tutorial.Next("Hunt", "Captured") == "Unload", "capturou: descarregar")
	Check.that(Tutorial.Next("Hunt", "Collected") == "Hunt", "fora de ordem não anda")
	Check.that(Tutorial.Next("Unload", "Unloaded") == "Collect", "descarregou: coletar")
	Check.that(Tutorial.Next("Collect", "Collected") == "Runner", "coletou: o corredor")
	Check.that(Tutorial.Next("Runner", "Captured", false) == "Runner", "outro alien não conclui")
	Check.that(Tutorial.Next("Runner", "Captured", true) == "Done", "corredor conclui")
	Check.that(Tutorial.Next("Hunt", "Skipped") == "Done", "pular encerra")
	Check.that(Tutorial.Next("Done", "Captured", true) == "Done", "fim é fim")

	Check.that(Tutorial.Resume("Unload", 0, 1) == "Collect", "mochila vazia e câmara cheia: coletar")
	Check.that(Tutorial.Resume("Unload", 0, 0) == "Hunt", "sem alien nenhum: caçar de novo")
	Check.that(Tutorial.Resume("Unload", 1, 0) == "Unload", "com alien na mochila segue")
	Check.that(Tutorial.Resume("Collect", 0, 0) == "Hunt", "vendeu o alien: caçar de novo")
	Check.that(Tutorial.Resume("Collect", 1, 0) == "Unload", "alien de volta à mochila")
	Check.that(Tutorial.Resume("Runner", 0, 0) == "Runner", "o corredor não depende de nada")
	Check.that(Tutorial.Resume("Done", 0, 0) == "Done", "quem terminou não recomeça")
	Check.that(Tutorial.Resume("???", 0, 0) == "Done", "passo desconhecido encerra")

	local state, left = Tutorial.Mutation(false, 100, 300)
	Check.that(state == "Locked" and left == 200, "antes dos 5 min a máquina está fechada")
	Check.that(Tutorial.Mutation(false, 300, 300) == "Free", "aos 5 min vem a grátis")
	Check.that(Tutorial.Mutation(true, 0, 300) == "Open", "depois de usada, normal")

	Check.that(Tutorial.HuntPhase(false, false, false, 80, 24) == "Walk", "longe: siga a seta")
	Check.that(Tutorial.HuntPhase(false, false, false, 20, 24) == "Bait", "perto: isca")
	Check.that(Tutorial.HuntPhase(false, false, true, 20, 24) == "Wait", "isca jogada: espere")
	Check.that(Tutorial.HuntPhase(false, true, false, 20, 24) == "Fire", "alien fora: dispare")
	Check.that(Tutorial.HuntPhase(true, true, false, 20, 24) == "Pull", "puxando")

	-- Primeiro puxão: nada faz o alien escapar, e segurar sem parar acaba capturando.
	local function pull()
		return Minigames.new(MinigameConfig, "Dorminhoco", {
			Seconds = Config.FirstPullSeconds,
			Jerks = 0,
			Power = 1,
			JerkSeconds = Harpoon.JerkSeconds,
			GraceSeconds = Harpoon.GraceSeconds,
			IdleTimeoutSeconds = Harpoon.IdleTimeoutSeconds,
			MaxSeconds = Harpoon.MaxPullSeconds,
			Safe = true,
			Random = function()
				return 0.5
			end,
		}, 0)
	end
	local idle = pull()
	Check.that(idle:Update(120) == "Pulling", "primeiro puxão: parado, o alien espera")
	idle:Input(1, 120)
	Check.that(idle:Update(120 + Config.FirstPullSeconds + 0.1) == "Captured", "depois é só segurar")
	local stubborn = pull()
	stubborn:Input(1, 0)
	Check.that(
		stubborn:Update(2) == "Pulling" and stubborn:GetState().Noise == 1,
		"barulho cheio não acorda"
	)
	Check.that(stubborn:Update(Config.FirstPullSeconds + 0.1) == "Captured", "segurar direto captura")

	-- Ganhos offline.
	local rules = { Fraction = 0.5, CapSeconds = 4 * 3600, ChamberCapSeconds = 1800, MinAwaySeconds = 60 }
	local chambers = { ["1"] = { Gps = 2, CollectedAt = 900 }, ["2"] = { Gps = 10, CollectedAt = 1000 } }
	local result = Offline.Settle(chambers, 1000, 1000 + 3600, rules)
	Check.that(result.Away == 3600 and result.Amount == 12 * 1800, "uma hora fora rende metade")
	Check.that(result.CollectedAt["1"] == 4500, "o que esperava no painel continua esperando")
	Check.that(result.CollectedAt["2"] == 4600, "sem Gosma retroativa no painel")
	Check.that(
		Offline.Settle(chambers, 1000, 1000 + 100 * 3600, rules).Amount == 12 * 7200,
		"limite de 4 horas"
	)
	Check.that(Offline.Settle(chambers, 1000, 1030, rules).Away == 0, "reentrada rápida não conta")
	Check.that(Offline.Settle(chambers, 0, 5000, rules).Amount == 0, "perfil novo não ganha")
	Check.that(Offline.Settle(chambers, 6000, 5000, rules).Amount == 0, "relógio para trás não ganha")
	local old = { ["1"] = { Gps = 1, CollectedAt = 0 } }
	Check.that(Offline.Settle(old, 10_000, 20_000, rules).CollectedAt["1"] == 18_200, "painel mantém o teto")
	local busy = { ["1"] = { Gps = 1, CollectedAt = 10_008 } }
	Check.that(
		Offline.Settle(busy, 10_000, 20_000, rules).CollectedAt["1"] == 20_000,
		"saiu com alien no tubo"
	)

	-- Catálogo.
	local states = { "Normal" }
	for _, mutation in Mutations.List do
		table.insert(states, mutation.Id)
	end
	Check.that(#states * #Species.List == 128, "16 espécies × 8 estados")
	local data = {}
	Check.that(Catalog.Register(data, "Zorp", "Normal"), "primeira vez é novidade")
	Check.that(not Catalog.Register(data, "Zorp", "Normal"), "segunda não é")
	Catalog.Register(data, "Zorp", "Cosmico")
	local mask = Catalog.Mask(data.Zorp, states)
	Check.that(mask == 1 + 128, "um bit por estado")
	Check.that(Catalog.Has(mask, 1) and Catalog.Has(mask, 8) and not Catalog.Has(mask, 2), "leitura dos bits")
	Check.that(Catalog.Count(mask, #states) == 2, "conta os descobertos")
	Check.that(Catalog.Mask(data.Ozzo, states) == 0, "espécie nunca vista")

	-- Caminho da seta: nenhum trecho atravessa parede.
	local room = BaseLayout.Room(6)
	local halfX, halfZ = room.Width / 2, room.Depth / 2
	local function walls(from, path): number
		local crossings = 0
		local previous = from
		for _, point in path do
			-- Só pela porta se pode cruzar o contorno da sala.
			local throughDoor = math.abs(previous.X) < room.DoorWidth / 2
				and math.abs(point.X) < room.DoorWidth / 2
				and math.min(previous.Z, point.Z) < -halfZ
			local bothInside = BaseLayout.Contains(room, previous.X, previous.Z, 0)
				and BaseLayout.Contains(room, point.X, point.Z, 0)
			if not throughDoor and not bothInside and Guide.Crosses(previous, point, halfX, halfZ) then
				crossings += 1
			end
			previous = point
		end
		return crossings
	end
	local mound = { X = 0, Z = Config.MoundRadius - Plots.RingRadius }
	local spawn = room.Spawn
	local routes = {
		{ "do spawn ao montinho", spawn, mound },
		{ "do montinho ao painel de descarga", mound, room.UnloadPanel },
		{ "do montinho ao painel de coleta", mound, room.CollectPanel },
		{ "do canto da sala para fora", { X = halfX - 2, Z = -halfZ + 2 }, mound },
		{ "do fundo da sala para a frente", { X = -4, Z = halfZ - 2 }, { X = 0, Z = -100 } },
		{ "de lado de fora para dentro", { X = 60, Z = 0 }, room.UnloadPanel },
		{ "da porta para dentro", { X = 0, Z = -halfZ - 3 }, room.UnloadPanel },
		{ "dentro da sala", spawn, room.CollectPanel },
	}
	for _, route in routes do
		local name, from, to = route[1], route[2], route[3]
		local path = Guide.Path(room, from, to)
		Check.that(path[#path] == to, `{name}: termina no destino`)
		Check.that(walls(from, path) == 0, `{name}: não atravessa parede`)
		Check.that(#path <= 6, `{name}: caminho curto`)
	end
	Check.that(#Guide.Path(room, spawn, room.CollectPanel) == 1, "dentro da sala é reto")
	local nextToDoor = Guide.Path(room, { X = 0, Z = -halfZ + 2 }, mound)
	Check.that(nextToDoor[1].Z < -halfZ, "no vão da porta a seta aponta para fora")
end
