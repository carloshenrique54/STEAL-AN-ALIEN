-- Corpos e animação dos aliens.

local Check = require("./lib/Check")
local Species = require("../src/shared/Config/Species")
local AlienAnimation = require("../src/shared/Logic/AlienAnimation")
local AlienRig = require("../src/shared/Logic/AlienRig")

local MAX_PIECES = 18

return function()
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

	local count = 0
	for _ in families do
		count += 1
	end
	Check.that(count == 8, `8 famílias em uso ({count})`)

	Check.that(AlienAnimation.EyeOpen("Idle", 0.05) < 0.5, "pisca")
	Check.that(AlienAnimation.EyeOpen("Idle", 1) == 1, "olho aberto na maior parte do tempo")
	local walk = AlienAnimation.Joint("Biped", "Leg", 1, -1, "Move", 0.1)
	local other = AlienAnimation.Joint("Biped", "Leg", 2, 1, "Move", 0.1)
	Check.near(walk.Pitch, -other.Pitch, 0.001, "as pernas alternam")
	Check.that(AlienAnimation.Joint("Biped", "Leg", 1, -1, "Idle", 0.1).Pitch == 0, "parado, pernas quietas")
end
