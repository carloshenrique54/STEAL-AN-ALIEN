-- Eventos de servidor: agenda (um por vez, aviso antes) e regras dos efeitos.

local Check = require("./lib/Check")
local Baits = require("../src/shared/Config/Baits")
local Events = require("../src/shared/Config/Events")
local Mutations = require("../src/shared/Config/Mutations")
local Rarities = require("../src/shared/Config/Rarities")
local Zones = require("../src/shared/Config/Zones")
local Shape = require("../src/shared/Logic/Shape")
local EventEffects = require("../src/shared/Logic/EventEffects")
local EventSchedule = require("../src/shared/Logic/EventSchedule")
local RarityRoll = require("../src/shared/Logic/RarityRoll")

return function()
	-- Tabela do GDD.
	Check.that(Events.ById.UfoRain.Seconds == 90, "Chuva de OVNIs dura 90 s")
	Check.that(Events.ById.RadStorm.Seconds == 60, "Tempestade Radioativa dura 60 s")
	Check.that(Events.WarningSeconds == 15, "aviso 15 s antes")
	Check.that(Events.Storm.MutationChance == 0.15, "15% de mutação no raio")
	Check.that(
		Events.IntervalMinSeconds == 600 and Events.IntervalMaxSeconds == 720,
		"a cada 10 a 12 minutos"
	)
	for _, event in Events.List do
		Check.that(event.Seconds >= 60 and event.Seconds <= 180, `{event.Id}: de 1 a 3 minutos`)
		Check.that(string.match(event.Color, "^#%x%x%x%x%x%x$") ~= nil, `{event.Id}: tem cor`)
		Check.that(
			event.Seconds + Events.WarningSeconds < Events.IntervalMinSeconds,
			`{event.Id}: cabe no intervalo`
		)
	end
	Check.that(Zones.ById[Events.Ufo.Zone] ~= nil, "zona das cápsulas existe")
	for _, zoneId in Events.Ufo.OpenZones do
		Check.that(Zones.ById[zoneId].CredentialCost ~= nil, `{zoneId}: é uma zona cercada`)
	end
	-- Toda cerca no caminho até a zona das cápsulas precisa cair.
	for _, zone in Zones.List do
		if zone.CredentialCost and zone.Outer.Radius >= Zones.ById[Events.Ufo.Zone].Outer.Radius then
			Check.that(table.find(Events.Ufo.OpenZones, zone.Id) ~= nil, `{zone.Id}: cerca no caminho cai`)
		end
	end
	Check.that(
		Events.Ufo.LandingOuterRadius < Shape.Bounds(Zones.ById[Events.Ufo.Zone].Outer),
		"cápsulas caem dentro da zona"
	)

	-- Rare ou melhor em dobro nas cápsulas.
	local multipliers = RarityRoll.Merge(Baits.BaseMultipliers, Events.Ufo.Multipliers)
	for _, rarity in Rarities.List do
		local expected = if rarity.Order >= Rarities.ById.Rare.Order then 2 else 1
		Check.that((multipliers[rarity.Id] or 1) == expected, `{rarity.Id}: peso x{expected} na cápsula`)
	end

	-- Agenda.
	local rules = Events
	local function half(): number
		return 0.5
	end
	local state = EventSchedule.new(rules, 0, 0)
	Check.that(state.NextStartAt == 600, "primeiro evento 10 min depois, no menor sorteio")
	Check.that(EventSchedule.new(rules, 0, 0.999999).NextStartAt <= 720, "no máximo 12 min")
	Check.that(EventSchedule.Step(state, rules, 584, half) == nil, "ainda não avisa")
	Check.that(EventSchedule.Step(state, rules, 585, half) == "Warned", "avisa 15 s antes")
	Check.that(state.Phase == "Warning" and state.PhaseEndsAt == 600, "contagem até o começo")
	Check.that(EventSchedule.Step(state, rules, 599, half) == nil, "aviso ainda correndo")
	Check.that(not EventSchedule.Force(state, rules, "RadStorm", 599, 15), "um evento por vez (aviso)")
	Check.that(EventSchedule.Step(state, rules, 600, half) == "Started", "começa")
	local first = state.EventId :: string
	Check.that(state.PhaseEndsAt == 600 + Events.ById[first].Seconds, "dura o tempo da tabela")
	Check.that(state.NextStartAt == 600 + 660, "próximo 11 min depois do começo")
	Check.that(not EventSchedule.Force(state, rules, "RadStorm", 601, 15), "um evento por vez (evento)")
	Check.that(EventSchedule.Step(state, rules, state.PhaseEndsAt, half) == "Ended", "termina")
	Check.that(state.Phase == "Idle" and state.EventId == nil and state.LastId == first, "volta a parado")
	Check.that(EventSchedule.Step(state, rules, 1245, half) == "Warned", "avisa o seguinte")
	Check.that(state.EventId ~= first, "não repete o evento anterior")

	for _, random in { 0, 0.49, 0.5, 0.999999 } do
		Check.that(EventSchedule.Pick(rules, "UfoRain", random) == "RadStorm", "depois dos OVNIs, tempestade")
		Check.that(EventSchedule.Pick(rules, nil, random) ~= nil, "primeiro sorteio vale")
	end
	Check.that(EventSchedule.Pick(rules, nil, 0) == "UfoRain", "sorteio baixo: primeiro da lista")
	Check.that(EventSchedule.Pick(rules, nil, 0.999999) == "RadStorm", "sorteio alto: último da lista")

	-- Debug: forçar e parar.
	local forced = EventSchedule.new(rules, 0, 0)
	Check.that(not EventSchedule.Force(forced, rules, "Nada", 10, 15), "evento desconhecido")
	Check.that(EventSchedule.Force(forced, rules, "RadStorm", 10, 0), "força sem aviso")
	Check.that(EventSchedule.Step(forced, rules, 10, half) == "Started", "começa no mesmo instante")
	Check.that(EventSchedule.Stop(forced, rules, 20, 0.5), "parar evento em curso")
	Check.that(EventSchedule.Step(forced, rules, 20, half) == "Ended", "termina no Step seguinte")
	Check.that(not EventSchedule.Stop(forced, rules, 21, 0.5), "nada a parar")

	local cancelled = EventSchedule.new(rules, 0, 0)
	EventSchedule.Step(cancelled, rules, 590, half)
	Check.that(EventSchedule.Stop(cancelled, rules, 591, 0), "cancelar o aviso")
	Check.that(cancelled.Phase == "Idle" and cancelled.NextStartAt == 591 + 600, "reagenda o cancelado")
	local early = EventSchedule.new(rules, 0, 0)
	EventSchedule.Force(early, rules, "UfoRain", 10, 15)
	EventSchedule.Stop(early, rules, 11, 0)
	Check.that(early.NextStartAt == 600, "cancelar um forçado não mexe na agenda")

	-- Raios.
	Check.that(EventEffects.StrikeAt(10, 50, 0) == 10, "sorteio baixo: raio já")
	Check.that(EventEffects.StrikeAt(10, 50, 0.5) == 30, "no meio do que resta")
	Check.that(EventEffects.StrikeAt(60, 57, 0.9) == 60, "passou do último instante: raio já")

	-- Mutação de graça só melhora.
	local radio = Mutations.ById.Radioativo.Multiplier
	local cosmic = Mutations.ById.Cosmico.Multiplier
	Check.that(EventEffects.IsBetterMutation(nil, radio), "alien sem mutação sempre ganha")
	Check.that(EventEffects.IsBetterMutation(radio, cosmic), "troca por uma melhor")
	Check.that(not EventEffects.IsBetterMutation(cosmic, radio), "não troca por pior")
	Check.that(not EventEffects.IsBetterMutation(cosmic, cosmic), "igual não muda")

	-- Voo do OVNI.
	local x, y, z = EventEffects.UfoOffset(45, 70, 24, 0)
	Check.that(math.abs(x - 45) < 1e-6 and y == 70 and math.abs(z) < 1e-6, "começa à frente do centro")
	local x2, _, z2 = EventEffects.UfoOffset(45, 70, 24, 6)
	Check.that(math.abs(x2) < 1e-6 and math.abs(z2 - 45) < 1e-6, "um quarto de volta")
end
