-- Corpos e animação dos aliens.

local Check = require("./lib/Check")
local Species = require("../src/shared/Config/Species")
local Appearance = require("../src/shared/Config/Appearance")
local AlienCards = require("../src/shared/Config/AlienCards")
local AlienMeshes = require("../src/shared/Config/AlienMeshes")
local AlienAnimation = require("../src/shared/Logic/AlienAnimation")
local AlienRig = require("../src/shared/Logic/AlienRig")

local MAX_PIECES = 18

return function()
	for id, seconds in Appearance do
		Check.that(Species.ById[id] ~= nil, `{id}: apresentação de uma espécie que existe`)
		Check.that(seconds >= 5 and seconds <= 10, `{id}: apresentação entre 5 e 10 s`)
	end

	for id, card in AlienCards do
		Check.that(Species.ById[id] ~= nil, `{id}: carta de uma espécie que existe`)
		Check.that(card.Description ~= "" and card.Family ~= "", `{id}: carta com texto`)
	end

	for _, species in Species.List do
		Check.that(AlienCards[species.Id] ~= nil, `{species.Id}: tem carta`)
	end

	local families: { [string]: boolean } = {}
	for _, species in Species.List do
		local id = species.Id
		families[species.Rig] = true
		local rig = AlienRig.Get(id)
		Check.that(rig ~= nil, `{id}: tem corpo`)
		if not rig then
			continue
		end
		Check.that(#rig.Pieces <= MAX_PIECES, `{id}: poucas peças para o celular ({#rig.Pieces})`)
		Check.that(rig.Lift - rig.Body[2] >= -1.02, `{id}: o corpo não entra no chão`)
		local eyes, lowest = 0, 0
		for _, piece in rig.Pieces do
			lowest = math.min(lowest, piece.Pivot[2] + piece.Offset[2])
			if piece.Kind == "Eye" then
				eyes += 1
				local x = piece.Pivot[1] / rig.Body[1]
				local y = (piece.Pivot[2] - rig.Lift) / rig.Body[2]
				local z = piece.Pivot[3] / rig.Body[3]
				Check.that(
					piece.Pivot[3] < 0 and x * x + y * y + z * z > 0.9,
					`{id}: olho na frente, por fora`
				)
			end
		end
		Check.that(eyes >= 1, `{id}: tem olho`)
		Check.that(lowest >= -1.05, `{id}: nenhuma peça enterrada ({lowest})`)

		for _, mood in { "Idle", "Move", "Struggle" } :: { AlienAnimation.Mood } do
			local calm = true
			for step = 0, 200 do
				local time = step * 0.083
				local body = AlienAnimation.Body(species.Rig, mood, time)
				if body.ScaleY < 0.7 or body.ScaleY > 1.4 or body.Rise < -0.2 or body.Rise > 0.5 then
					calm = false
				end
				for _, piece in rig.Pieces do
					local joint =
						AlienAnimation.Joint(species.Rig, piece.Kind, piece.Index, piece.Side, mood, time)
					if math.abs(joint.X) > 0.4 or math.abs(joint.Y) > 0.4 or math.abs(joint.Pitch) > 60 then
						calm = false
					end
				end
			end
			Check.that(calm, `{id} ({mood}): animação dentro dos limites`)
		end
	end

	for id, parts in AlienMeshes do
		Check.that(Species.ById[id] ~= nil, `{id}: malha de espécie que existe`)
		Check.that(#parts <= MAX_PIECES, `{id}: poucas malhas para o celular ({#parts})`)
		local seen: { [number]: boolean } = {}
		local lowest = 0
		for _, piece in parts do
			Check.that(piece.Mesh > 0 and not seen[piece.Mesh], `{id}: malha {piece.Mesh} usada uma vez`)
			seen[piece.Mesh] = true
			lowest = math.min(lowest, piece.Center[2] - piece.Size[2] / 2)
			if piece.Kind == "Eye" or piece.Kind == "Shut" then
				Check.that(piece.Center[3] < 0 and piece.Center[1] * piece.Side > 0, `{id}: olho na frente`)
			end
		end
		Check.that(lowest >= -1.05, `{id}: a malha não entra no chão ({lowest})`)
	end

	local count = 0
	for _ in families do
		count += 1
	end
	Check.that(count == 8, `8 famílias em uso ({count})`)

	Check.that(not AlienAnimation.Awake("Idle", false, nil), "dorminhoco parado dorme")
	Check.that(not AlienAnimation.Awake("Struggle", true, nil), "arpoado visto por outro continua dormindo")
	Check.that(not AlienAnimation.Awake("Struggle", true, 0.5), "pouco barulho não acorda")
	Check.that(AlienAnimation.Awake("Struggle", true, 1), "barulho cheio acorda")
	Check.that(AlienAnimation.Awake("Struggle", false, nil), "carregado ou no tubo está acordado")
	for step = 0, 100 do
		local calm = AlienAnimation.Bubble(step * 0.1, false, nil)
		local loud = AlienAnimation.Bubble(step * 0.1, true, 0.8)
		if calm.Scale < 0.7 or calm.Scale > 1.2 or loud.Scale <= calm.Scale or math.abs(loud.Shake) > 0.1 then
			Check.that(false, `bolha fora dos limites em {step}`)
		end
	end

	Check.that(AlienAnimation.EyeOpen("Idle", 0.05) < 0.5, "pisca")
	Check.that(AlienAnimation.EyeOpen("Idle", 1) == 1, "olho aberto na maior parte do tempo")
	local walk = AlienAnimation.Joint("Biped", "Leg", 1, -1, "Move", 0.1)
	local other = AlienAnimation.Joint("Biped", "Leg", 2, 1, "Move", 0.1)
	Check.near(walk.Pitch, -other.Pitch, 0.001, "as pernas alternam")
	Check.that(AlienAnimation.Joint("Biped", "Leg", 1, -1, "Idle", 0.1).Pitch == 0, "parado, pernas quietas")
end
