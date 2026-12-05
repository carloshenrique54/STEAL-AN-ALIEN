-- Roubo e defesa (Etapa 7): cada proteção, a Trava, os selos e os lasers.

local Check = require("./lib/Check")
local Economy = require("../src/shared/Config/Economy")
local Security = require("../src/shared/Config/Security")
local DoorLock = require("../src/shared/Logic/DoorLock")
local Laser = require("../src/shared/Logic/Laser")
local Seals = require("../src/shared/Logic/Seals")
local Steal = require("../src/shared/Logic/Steal")

local rules = {
	NoviceSeconds = Economy.NoviceProtectionSeconds,
	VictimCooldownSeconds = Security.Steal.VictimCooldownSeconds,
	PredatorRatio = Security.Steal.PredatorRatio,
}

-- Um roubo que todas as regras liberam; cada caso muda uma coisa.
local function attempt(changes: { [string]: any }?): any
	local base: { [string]: any } = {
		OwnLab = false,
		ThiefStunned = false,
		ThiefPulling = false,
		ThiefCarrying = false,
		ThiefFreeChambers = 1,
		ThiefPlaytime = 3600,
		VictimPlaytime = 3600,
		VictimMenuSeconds = 0,
		DoorLocked = false,
		Sealed = false,
		InExperiment = false,
		BeingStolen = false,
		LastSuccessAt = nil,
		Now = 100_000,
		ThiefValue = 100,
		VictimValue = 100,
	}
	for key, value in changes or {} do
		base[key] = value
	end
	return base
end

local function blockOf(changes: { [string]: any }?): string?
	return (Steal.Check(attempt(changes), rules))
end

local function checkRules()
	Check.that(blockOf() == nil, "sem proteção nenhuma, o roubo é liberado")
	Check.that(blockOf({ OwnLab = true }) == "OwnLab", "ninguém rouba o próprio laboratório")
	Check.that(blockOf({ ThiefStunned = true }) == "Stunned", "atordoado não rouba")
	Check.that(blockOf({ ThiefPulling = true }) == "Pulling", "no meio de um puxão não rouba")
	Check.that(blockOf({ ThiefCarrying = true }) == "Carrying", "um alien por vez")
	Check.that(blockOf({ ThiefFreeChambers = 0 }) == "NoFreeChamber", "precisa de câmara livre")
	Check.that(blockOf({ DoorLocked = true }) == "DoorLocked", "porta trancada")
	Check.that(blockOf({ Sealed = true }) == "Sealed", "Câmara Selada")
	Check.that(blockOf({ InExperiment = true }) == "Experiment", "alien na Câmara de Mutação")
	Check.that(blockOf({ BeingStolen = true }) == "Taken", "alien já levado por outro")

	-- Novato: 15 minutos de jogo, valendo para os dois lados.
	Check.that(rules.NoviceSeconds == 900, "novato = 15 minutos")
	local block, left = Steal.Check(attempt({ VictimPlaytime = 600 }), rules)
	Check.that(block == "VictimNovice" and left == 300, "vítima novata, faltam 5 min")
	block, left = Steal.Check(attempt({ ThiefPlaytime = 0 }), rules)
	Check.that(block == "ThiefNovice" and left == 900, "novato também não rouba")
	Check.that(blockOf({ ThiefPlaytime = 900, VictimPlaytime = 900 }) == nil, "aos 15 min acaba")

	-- Quem ainda está no menu não pode ser roubado.
	block, left = Steal.Check(attempt({ VictimMenuSeconds = 42 }), rules)
	Check.that(block == "VictimInMenu" and left == 42, "vítima no menu, faltam 42 s")

	-- Uma vez a cada 10 minutos contra a mesma vítima.
	Check.that(rules.VictimCooldownSeconds == 600, "limite por vítima = 10 min")
	block, left = Steal.Check(attempt({ LastSuccessAt = 99_700 }), rules)
	Check.that(block == "VictimCooldown" and left == 300, "5 min depois ainda não pode")
	Check.that(blockOf({ LastSuccessAt = 99_400 }) == nil, "10 min depois pode de novo")

	-- Anti-predador: mais de 20× o valor da vítima.
	Check.that(rules.PredatorRatio == 20, "anti-predador = 20×")
	Check.that(blockOf({ ThiefValue = 2000, VictimValue = 100 }) == nil, "20× exatos ainda pode")
	Check.that(blockOf({ ThiefValue = 2001, VictimValue = 100 }) == "Predator", "acima de 20× não")
	Check.that(blockOf({ ThiefValue = 0, VictimValue = 100_000 }) == nil, "o fraco rouba o forte")

	Check.that(Steal.IsStunned(12, 10) and not Steal.IsStunned(12, 12), "atordoado até o fim do tempo")
	Check.that(not Steal.IsStunned(nil, 0), "sem atributo, não está atordoado")

	Check.near(Steal.CarrySpeed(16, Security.Steal.CarrySlowFraction), 10.4, "carregando: 35% mais lento")

	local check = Security.CarryCheck
	local speed = Steal.CarrySpeed(16, Security.Steal.CarrySlowFraction)
	Check.that(
		not Steal.TooFast(speed, 1, speed, check.SpeedTolerance, check.SlackStuds),
		"andar carregando não acusa"
	)
	Check.that(Steal.TooFast(40, 1, speed, check.SpeedTolerance, check.SlackStuds), "correr muito mais acusa")
end

local function checkDoor()
	local seconds = Security.Door.LockSecondsByLevel
	Check.that(seconds[1] == 60 and seconds[2] == 75 and seconds[3] == 90, "Trava 60 / 75 / 90 s")
	Check.that(Security.Door.CooldownSeconds == 60, "recarga de 60 s")
	Check.that(Security.Door.ShieldSeconds == 120, "escudo pós-roubo de 2 min")

	local door = DoorLock.new()
	Check.that(not DoorLock.IsLocked(door, 10), "começa destrancada")
	Check.that(DoorLock.Press(door, 10, 60, 60) == nil, "aperta e tranca")
	Check.that(DoorLock.IsLocked(door, 69) and not DoorLock.IsLocked(door, 70), "destranca em 60 s")
	Check.that(DoorLock.Press(door, 30, 60, 60) == "Locked", "trancada não se aperta de novo")
	Check.that(DoorLock.Press(door, 100, 60, 60) == "Cooldown", "recarga conta do fim da trava")
	Check.near(DoorLock.CooldownRemaining(door, 100), 30, "faltam 30 s de recarga")
	Check.that(DoorLock.Press(door, 130, 60, 60) == nil, "recarregada")

	local robbed = DoorLock.new()
	DoorLock.Shield(robbed, 0, 120)
	Check.that(DoorLock.IsLocked(robbed, 119) and not DoorLock.IsLocked(robbed, 120), "escudo de 2 min")
	Check.that(DoorLock.Press(robbed, 50, 60, 60) == "Locked", "com escudo já está trancada")
	Check.that(DoorLock.Press(robbed, 121, 60, 60) == nil, "o escudo não gasta a recarga")
	DoorLock.Shield(robbed, 125, 10)
	Check.near(DoorLock.LockedRemaining(robbed, 125), 56, "escudo curto não encurta a trava")
end

local function checkSeals()
	local slots = Security.Seal.SlotsByLevel
	Check.that(slots[1] == 1 and slots[3] == 3, "de 1 a 3 Câmaras Seladas")

	local one: { [string]: boolean } = {}
	Check.that(Seals.Toggle(one, "a", 1) == "Sealed" and one.a, "sela o primeiro")
	Check.that(Seals.Toggle(one, "b", 1) == "Moved" and one.b and not one.a, "com um selo, ele muda")
	Check.that(Seals.Toggle(one, "b", 1) == "Unsealed" and Seals.Count(one) == 0, "tira o selo")

	local two: { [string]: boolean } = {}
	Seals.Toggle(two, "a", 2)
	Seals.Toggle(two, "b", 2)
	Check.that(Seals.Toggle(two, "c", 2) == "Full" and not two.c, "com dois ocupados, recusa o terceiro")
end

local function checkLasers()
	local lasers = Security.Lasers
	local rhythm = { OnSeconds = lasers.OnSeconds, OffSeconds = lasers.OffSeconds }
	local period = lasers.OnSeconds + lasers.OffSeconds
	Check.that(
		Laser.IsOn(rhythm, 0, 0.1) and not Laser.IsOn(rhythm, 0, lasers.OnSeconds + 0.1),
		"liga e desliga"
	)
	Check.that(Laser.IsOn(rhythm, 0, period * 7 + 0.1), "o ritmo se repete")
	Check.that(Laser.IsOn(rhythm, 0.5, 0.6) and not Laser.IsOn(rhythm, 0.5, 0.4), "atraso desloca o ritmo")
	Check.that(not Laser.IsHot(rhythm, 0, 0.05, lasers.GraceSeconds), "folga ao acender")
	Check.that(Laser.IsHot(rhythm, 0, lasers.OnSeconds / 2, lasers.GraceSeconds), "no meio, derruba")
	Check.that(Laser.IsWarning(rhythm, 0, period - 0.1, lasers.WarnSeconds), "avisa antes de acender")
	Check.that(not Laser.IsWarning(rhythm, 0, lasers.OnSeconds + 0.1, lasers.WarnSeconds), "sem aviso cedo")

	Check.that(Laser.Crosses(0, 5, 3, 0.9), "atravessar a faixa conta, mesmo num salto")
	Check.that(Laser.Crosses(3.5, 3.6, 3, 0.9), "parado dentro da faixa conta")
	Check.that(not Laser.Crosses(0, 2, 3, 0.9), "antes da faixa não conta")

	-- Dá para passar: o feixe fica apagado por mais tempo do que leva para cruzar a faixa dele,
	-- andando carregado.
	local crossing = (2 * lasers.HalfThickness + 2) / Steal.CarrySpeed(16, Security.Steal.CarrySlowFraction)
	Check.that(lasers.OffSeconds > crossing * 2, "há tempo de sobra para passar apagado")

	-- E existe um instante em que quem anda sem parar atravessa os dois feixes.
	local speed = Steal.CarrySpeed(16, Security.Steal.CarrySlowFraction)
	local passable = false
	for start = 0, period, 0.05 do
		local hit = false
		for _, row in lasers.Rows do
			-- Saindo da base: parte de 10 studs para dentro e anda em direção à porta.
			for depth = 10, 0, -0.2 do
				local time = start + (10 - depth) / speed
				if
					math.abs(depth - row.Depth) <= lasers.HalfThickness
					and Laser.IsHot(rhythm, row.Phase, time, lasers.GraceSeconds)
				then
					hit = true
				end
			end
		end
		passable = passable or not hit
	end
	Check.that(passable, "dá para cruzar o corredor sem parar, no tempo certo")
end

return function()
	checkRules()
	checkDoor()
	checkSeals()
	checkLasers()
end
