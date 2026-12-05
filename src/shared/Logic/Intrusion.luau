--!strict
-- O alarme de um invasor, passo a passo (puro, testado no Lune). O chamador diz em que zona o
-- jogador está sem poder (nil = em nenhuma) e executa o que for devolvido.

export type Config = { WarnSeconds: number, ShotSeconds: number }

export type State = {
	Zone: string,
	-- Instante em que o alarme tocou.
	Since: number,
	NextShot: number,
}

-- "Alarm": acabou de invadir. "Shot": um soldado atira agora. "Clear": o alarme acabou.
export type Happening = "Alarm" | "Shot" | "Clear"

local Intrusion = {}

function Intrusion.Step(config: Config, state: State?, zoneId: string?, now: number): (State?, Happening?)
	if not zoneId then
		return nil, if state then "Clear" else nil
	end
	if not state then
		return { Zone = zoneId, Since = now, NextShot = now + config.WarnSeconds }, "Alarm"
	end
	-- Passar de uma zona restrita para outra não recomeça a contagem.
	state.Zone = zoneId
	if now >= state.NextShot then
		state.NextShot = now + config.ShotSeconds
		return state, "Shot"
	end
	return state, nil
end

export type Segment = { AX: number, AZ: number, BX: number, BZ: number }
export type Wire = { Bottom: number, Top: number, Reach: number }

-- O corpo (de `feet` a `head` de altura, centro em x, z) encosta na fiação de algum pedaço do muro?
function Intrusion.TouchesWire(
	wire: Wire,
	segments: { Segment },
	x: number,
	z: number,
	feet: number,
	head: number
): boolean
	if head < wire.Bottom or feet > wire.Top then
		return false
	end
	for _, segment in segments do
		local alongX, alongZ = segment.BX - segment.AX, segment.BZ - segment.AZ
		local squared = alongX * alongX + alongZ * alongZ
		local t = if squared > 0
			then math.clamp(((x - segment.AX) * alongX + (z - segment.AZ) * alongZ) / squared, 0, 1)
			else 0
		local offX, offZ = x - segment.AX - alongX * t, z - segment.AZ - alongZ * t
		if offX * offX + offZ * offZ <= wire.Reach * wire.Reach then
			return true
		end
	end
	return false
end

-- Segundos entre o alarme e a queda de quem ficar parado.
function Intrusion.SecondsToFall(config: Config, health: number, damage: number): number
	local shots = math.ceil(health / damage)
	return config.WarnSeconds + (shots - 1) * config.ShotSeconds
end

return Intrusion
