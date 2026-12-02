-- Puxão do Arpão e mira assistida.

local Check = require("./lib/Check")
local Aim = require("../src/shared/Logic/Aim")
local Harpoon = require("../src/shared/Config/Harpoon")
local Pull = require("../src/shared/Logic/Pull")
local Rarities = require("../src/shared/Config/Rarities")

local function plan(seconds: number, markers: { number })
	return {
		Seconds = seconds,
		Markers = markers,
		JerkSeconds = 1.3,
		GraceSeconds = 0.7,
		IdleTimeoutSeconds = 3,
		MaxSeconds = 30,
	}
end

return function()
	-- Common: sem trancos, 1,5 s segurando.
	local p = Pull.new(plan(1.5, {}), 0)
	p:SetHolding(true, 0)
	Check.that(p:Update(0.75) == "Pulling", "no meio ainda puxando")
	Check.near(p:GetProgress(), 0.5, "metade da barra em 0,75 s")
	Check.that(p:Update(1.49) == "Pulling", "quase lá")
	Check.that(p:Update(1.51) == "Captured", "capturado em 1,5 s")

	-- Soltar pausa a barra.
	p = Pull.new(plan(2, {}), 0)
	p:SetHolding(true, 0)
	p:SetHolding(false, 1)
	Check.near(p:GetProgress(), 0.5, "soltou com metade")
	p:Update(2.5)
	Check.near(p:GetProgress(), 0.5, "barra não anda sem segurar")
	p:SetHolding(true, 2.5)
	Check.that(p:Update(3.49) == "Pulling", "retomou e ainda não acabou")
	Check.that(p:Update(3.51) == "Captured", "capturado depois de 2 s no total segurando")

	-- Um tranco em 50%: soltar a tempo salva o puxão.
	p = Pull.new(plan(4, { 0.5 }), 0)
	p:SetHolding(true, 0)
	p:Update(1.99)
	Check.that(not p:IsJerking(), "antes do tranco")
	p:Update(2.01)
	Check.that(p:IsJerking(), "tranco começa em 50% do progresso")
	p:SetHolding(false, 2.3)
	Check.that(p:Update(3.4) == "Pulling", "soltou a tempo: o cabo aguenta")
	Check.that(not p:IsJerking(), "tranco acabou")
	Check.near(p:GetProgress(), 0.5, "barra parada durante o tranco")
	p:SetHolding(true, 3.4)
	Check.that(p:Update(5.39) == "Pulling", "falta pouco")
	Check.that(p:Update(5.41) == "Captured", "capturado")

	-- Segurar durante o tranco arrebenta o cabo, mas só depois da tolerância.
	p = Pull.new(plan(4, { 0.5 }), 0)
	p:SetHolding(true, 0)
	Check.that(p:Update(2.69) == "Pulling", "dentro da tolerância (latência)")
	Check.that(p:Update(2.71) == "Broken", "segurou depois da tolerância: arrebenta")

	-- Soltar dentro da tolerância e apertar de novo no meio do tranco também arrebenta.
	p = Pull.new(plan(4, { 0.5 }), 0)
	p:SetHolding(true, 0)
	p:SetHolding(false, 2.65)
	p:SetHolding(true, 2.9)
	Check.that(p:Update(3.0) == "Broken", "reapertou no meio do tranco")

	-- Nunca segurar: o alien escapa depois do limite parado.
	p = Pull.new(plan(2, {}), 0)
	Check.that(p:Update(2.99) == "Pulling", "ainda dentro do limite")
	Check.that(p:Update(3.01) == "Escaped", "parado demais: escapa")

	-- Não dá para esperar os trancos passarem: eles dependem do progresso.
	p = Pull.new(plan(4, { 0.5 }), 0)
	p:Update(2.9)
	p:SetHolding(true, 2.9)
	p:Update(4.9)
	Check.that(p:IsJerking() or p:GetStatus() ~= "Captured", "esperar não pula o tranco")

	-- Duração máxima.
	local long = plan(100, {})
	p = Pull.new(long, 0)
	p:SetHolding(true, 0)
	Check.that(p:Update(31) == "Escaped", "passou da duração máxima")

	-- Estado final não muda mais.
	p = Pull.new(plan(1, {}), 0)
	p:SetHolding(true, 0)
	p:Update(2)
	p:SetHolding(false, 3)
	Check.that(p:GetStatus() == "Captured", "capturado continua capturado")

	-- Plano: força divide o tempo; marcas crescentes dentro da faixa e na quantidade certa.
	local tier = Harpoon.Pull.Rare
	local made = Pull.MakePlan({
		Seconds = tier.Seconds,
		Jerks = tier.Jerks,
		Power = 2,
		JerkSeconds = Harpoon.JerkSeconds,
		GraceSeconds = Harpoon.GraceSeconds,
		IdleTimeoutSeconds = Harpoon.IdleTimeoutSeconds,
		MaxSeconds = Harpoon.MaxPullSeconds,
	}, { 0, 1 })
	Check.near(made.Seconds, tier.Seconds / 2, "força 2 divide o tempo")
	Check.that(#made.Markers == tier.Jerks, "número de trancos")
	local ordered = true
	for i, marker in made.Markers do
		if marker <= 0.1 or marker >= 0.9 or (i > 1 and marker <= made.Markers[i - 1]) then
			ordered = false
		end
	end
	Check.that(ordered, "marcas crescentes entre 10% e 90%")

	-- Toda raridade tem configuração de puxão; mais rara = mais difícil.
	local previousSeconds, previousJerks = 0, -1
	for _, rarity in Rarities.List do
		local entry = Harpoon.Pull[rarity.Id]
		Check.that(entry ~= nil, `{rarity.Id} tem puxão`)
		if entry then
			Check.that(
				entry.Seconds > previousSeconds and entry.Jerks >= previousJerks,
				`{rarity.Id} mais difícil que a anterior`
			)
			previousSeconds, previousJerks = entry.Seconds, entry.Jerks
		end
	end
	Check.that(
		Harpoon.Pull.Common.Jerks == 0 and Harpoon.Pull.Common.Seconds == 1.5,
		"Common: 1,5 s e sem trancos"
	)

	-- Mira assistida.
	local origin = { X = 0, Y = 0, Z = 0 }
	local forward = { X = 0, Y = 0, Z = 5 }
	local cone = math.rad(Harpoon.ConeHalfAngleDegrees)
	local near = { Id = 1, X = 0, Y = 0, Z = 10 }
	local far = { Id = 2, X = 0, Y = 0, Z = 30 }
	local side = { Id = 3, X = 30, Y = 0, Z = 10 }
	local tooFar = { Id = 4, X = 0, Y = 0, Z = 50 }
	local behind = { Id = 5, X = 0, Y = 0, Z = -5 }

	Check.that(
		Aim.PickTarget(origin, forward, { far, near, side, tooFar, behind }, 40, cone) == 1,
		"pega o mais próximo no cone"
	)
	Check.that(
		Aim.PickTarget(origin, forward, { far, side, tooFar, behind }, 40, cone) == 2,
		"sem o próximo, pega o seguinte"
	)
	Check.that(
		Aim.PickTarget(origin, forward, { side, tooFar, behind }, 40, cone) == nil,
		"fora do cone ou do alcance: nada"
	)
	Check.that(
		Aim.PickTarget(origin, { X = 0, Y = 0, Z = 0 }, { near }, 40, cone) == nil,
		"direção zero não mira"
	)
	Check.that(Aim.PickTarget(origin, forward, {}, 40, cone) == nil, "sem candidatos")
	local slight = { Id = 6, X = 5, Y = 0, Z = 10 } -- ~26° do eixo: dentro de 35°
	Check.that(Aim.PickTarget(origin, forward, { slight }, 40, cone) == 6, "dentro do cone por pouco")
end
