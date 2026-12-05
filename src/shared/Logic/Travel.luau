--!strict
-- Quem pode se teleportar. Puro e testado no Lune.

export type State = {
	Carrying: boolean,
	Pulling: boolean,
	Stunned: boolean,
	-- Segundos que faltam da recarga (0 ou menos = pronto).
	Cooldown: number,
}

local Travel = {}

-- O motivo da recusa, para mostrar ao jogador, ou nil se pode ir.
function Travel.Refusal(state: State): string?
	if state.Carrying then
		return "Com um alien roubado é no pé, chefe!"
	elseif state.Stunned then
		return "Atordoado não dá para teleportar."
	elseif state.Pulling then
		return "Termine o puxão antes de teleportar."
	elseif state.Cooldown > 0 then
		return `Teleporte recarregando: {math.ceil(state.Cooldown)} s.`
	end
	return nil
end

return Travel
