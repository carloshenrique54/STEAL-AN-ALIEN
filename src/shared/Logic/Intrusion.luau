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

-- Segundos entre o alarme e a queda de quem ficar parado.
function Intrusion.SecondsToFall(config: Config, health: number, damage: number): number
	local shots = math.ceil(health / damage)
	return config.WarnSeconds + (shots - 1) * config.ShotSeconds
end

return Intrusion
