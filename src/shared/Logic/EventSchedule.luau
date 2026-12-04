--!strict
-- Agenda dos eventos de servidor (testável no Lune): parado → aviso → evento → parado. Só um por
-- vez. O chamador passa o relógio (Workspace:GetServerTimeNow) e o sorteio (0 <= n < 1).

export type Rules = {
	IntervalMinSeconds: number,
	IntervalMaxSeconds: number,
	WarningSeconds: number,
	List: { { Id: string, Seconds: number } },
}

export type Phase = "Idle" | "Warning" | "Active"

export type State = {
	Phase: Phase,
	-- Evento anunciado ou em curso.
	EventId: string?,
	-- Fim do aviso ou do evento.
	PhaseEndsAt: number,
	-- Quando o próximo evento deve começar (o aviso vem antes).
	NextStartAt: number,
	LastId: string?,
}

export type Change = "Warned" | "Started" | "Ended"

local EventSchedule = {}

local function interval(rules: Rules, random: number): number
	return rules.IntervalMinSeconds + random * (rules.IntervalMaxSeconds - rules.IntervalMinSeconds)
end

local function secondsOf(rules: Rules, eventId: string): number?
	for _, event in rules.List do
		if event.Id == eventId then
			return event.Seconds
		end
	end
	return nil
end

function EventSchedule.new(rules: Rules, now: number, random: number): State
	return {
		Phase = "Idle",
		EventId = nil,
		PhaseEndsAt = 0,
		NextStartAt = now + interval(rules, random),
		LastId = nil,
	}
end

-- Sorteia o próximo evento, sem repetir o anterior quando há outro.
function EventSchedule.Pick(rules: Rules, lastId: string?, random: number): string
	local candidates: { string } = {}
	for _, event in rules.List do
		if event.Id ~= lastId or #rules.List == 1 then
			table.insert(candidates, event.Id)
		end
	end
	return candidates[math.min(#candidates, math.floor(random * #candidates) + 1)]
end

local function warn(state: State, eventId: string, now: number, seconds: number)
	state.Phase = "Warning"
	state.EventId = eventId
	state.PhaseEndsAt = now + seconds
end

-- Avança no máximo uma fase e diz o que aconteceu.
function EventSchedule.Step(state: State, rules: Rules, now: number, random: () -> number): Change?
	if state.Phase == "Idle" then
		if now < state.NextStartAt - rules.WarningSeconds then
			return nil
		end
		warn(state, EventSchedule.Pick(rules, state.LastId, random()), now, rules.WarningSeconds)
		return "Warned"
	end
	if now < state.PhaseEndsAt then
		return nil
	end
	local eventId = state.EventId :: string
	if state.Phase == "Warning" then
		state.Phase = "Active"
		state.PhaseEndsAt = now + (secondsOf(rules, eventId) :: number)
		state.NextStartAt = now + interval(rules, random())
		return "Started"
	end
	state.Phase = "Idle"
	state.LastId = eventId
	state.EventId = nil
	return "Ended"
end

-- Debug: anuncia um evento agora. Falha se outro está anunciado ou em curso.
function EventSchedule.Force(
	state: State,
	rules: Rules,
	eventId: string,
	now: number,
	warningSeconds: number
): boolean
	if state.Phase ~= "Idle" or not secondsOf(rules, eventId) then
		return false
	end
	warn(state, eventId, now, math.max(0, warningSeconds))
	return true
end

-- Debug: um aviso é cancelado; um evento em curso passa a terminar no próximo Step.
function EventSchedule.Stop(state: State, rules: Rules, now: number, random: number): boolean
	if state.Phase == "Idle" then
		return false
	end
	if state.Phase == "Active" then
		state.PhaseEndsAt = now
		return true
	end
	state.Phase = "Idle"
	state.EventId = nil
	-- Sem isto o evento cancelado seria anunciado de novo no instante seguinte.
	if now >= state.NextStartAt - rules.WarningSeconds then
		state.NextStartAt = now + interval(rules, random)
	end
	return true
end

return EventSchedule
