-- Cercas com portões, alarme e soldados.

local Check = require("./lib/Check")
local Config = require("../src/shared/Config/Intrusion")
local Zones = require("../src/shared/Config/Zones")
local FenceLayout = require("../src/shared/Logic/FenceLayout")
local Intrusion = require("../src/shared/Logic/Intrusion")
local Shape = require("../src/shared/Logic/Shape")

local SEGMENT = 12

local function distance(ax: number, az: number, bx: number, bz: number): number
	return math.sqrt((ax - bx) ^ 2 + (az - bz) ^ 2)
end

return function()
	-- Alarme.
	local state, happening = Intrusion.Step(Config, nil, nil, 10)
	Check.that(state == nil and happening == nil, "fora da zona nada acontece")
	state, happening = Intrusion.Step(Config, nil, "Canyon", 10)
	Check.that(happening == "Alarm" and state ~= nil, "invadiu: alarme")
	state, happening = Intrusion.Step(Config, state, "Canyon", 10 + Config.WarnSeconds - 0.1)
	Check.that(happening == nil, "dá tempo de voltar")
	state, happening = Intrusion.Step(Config, state, "Canyon", 10 + Config.WarnSeconds)
	Check.that(happening == "Shot", "primeiro tiro depois do aviso")
	state, happening = Intrusion.Step(Config, state, "Canyon", 10 + Config.WarnSeconds + 0.1)
	Check.that(happening == nil, "um tiro por intervalo")
	state, happening = Intrusion.Step(Config, state, "Crater", 10 + Config.WarnSeconds + Config.ShotSeconds)
	Check.that(
		happening == "Shot" and state ~= nil and state.Zone == "Crater",
		"trocar de zona não recomeça"
	)
	state, happening = Intrusion.Step(Config, state, nil, 20)
	Check.that(happening == "Clear" and state == nil, "saiu: alarme desligado")

	local fall = Intrusion.SecondsToFall(Config, 100, Config.Damage)
	Check.that(Config.WarnSeconds >= 2, "aviso de pelo menos 2 s")
	Check.that(fall > Config.WarnSeconds + 1.5 and fall < 6, `cai depressa, mas dá para tentar ({fall} s)`)

	-- Fiação elétrica.
	local wall = { { AX = 0, AZ = 0, BX = 10, BZ = 0 } }
	local wire = Config.Wire
	local function touches(x: number, z: number, height: number): boolean
		return Intrusion.TouchesWire(wire, wall, x, z, height - Config.BodyBelow, height + Config.BodyAbove)
	end
	Check.that(touches(5, 2.4, 23), "encostado na altura dos fios: choque")
	Check.that(touches(5, -2.4, 23), "dos dois lados do muro")
	Check.that(not touches(5, 2.4, 10), "no chão não leva choque, nem pulando")
	Check.that(not touches(5, 6, 23), "longe do muro não leva choque")
	Check.that(not touches(18, 0, 23), "além do fim do pedaço (portão) não leva choque")
	Check.that(not touches(5, 0, wire.Top + Config.BodyBelow + 1), "acima da fiação não conta")
	Check.that(wire.Bottom - Config.BodyAbove > 3 + 7.5, "um pulo normal não alcança os fios")

	-- Cercas.
	Check.that(#Zones.GateDegrees == 4, "4 portões")
	for _, zone in Zones.List do
		if not zone.CredentialCost then
			continue
		end
		local function radiusAt(angle: number): number
			return Shape.Radius(zone.Outer, angle)
		end
		local fence = FenceLayout.Build(radiusAt, Zones.GateDegrees, Zones.GateWidth, SEGMENT)
		Check.that(#fence.Gates == 4 and #fence.Arcs == 4, `{zone.Id}: 4 portões e 4 trechos`)
		local joined, short, wide = true, true, true
		for index, arc in fence.Arcs do
			local gate = fence.Gates[index]
			local following = fence.Gates[index % 4 + 1]
			if distance(arc[1].AX, arc[1].AZ, gate.BX, gate.BZ) > 1e-6 then
				joined = false
			end
			if distance(arc[#arc].BX, arc[#arc].BZ, following.AX, following.AZ) > 1e-6 then
				joined = false
			end
			for step, segment in arc do
				if distance(segment.AX, segment.AZ, segment.BX, segment.BZ) > SEGMENT * 1.25 then
					short = false
				end
				if
					step > 1
					and distance(segment.AX, segment.AZ, arc[step - 1].BX, arc[step - 1].BZ) > 1e-6
				then
					joined = false
				end
			end
			local width = distance(gate.AX, gate.AZ, gate.BX, gate.BZ)
			if math.abs(width - Zones.GateWidth) > 3 then
				wide = false
			end
		end
		Check.that(joined, `{zone.Id}: cerca sem fresta fora dos portões`)
		Check.that(short, `{zone.Id}: pedaços curtos, acompanhando o contorno`)
		Check.that(wide, `{zone.Id}: portões na largura pedida`)
	end
end
