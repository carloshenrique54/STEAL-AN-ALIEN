--!strict
-- Eventos de servidor (GDD seção 11): segue a agenda de Logic/EventSchedule (um por vez, aviso
-- antes), liga e desliga os efeitos (server/Events/<Id>) e replica a fase nos atributos do
-- Workspace EventId, EventPhase ("Warning" ou "Active") e EventEndsAt (GetServerTimeNow).

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Config = require(ReplicatedStorage.Shared.Config.Events)
local EventSchedule = require(ReplicatedStorage.Shared.Logic.EventSchedule)
local RadStorm = require(script.Parent.Parent.Events.RadStorm)
local UfoRain = require(script.Parent.Parent.Events.UfoRain)

type Effect = {
	Start: (endsAt: number) -> (),
	Step: (now: number) -> (),
	Stop: () -> (),
}

-- A tabela de Config tem mais campos do que a agenda usa.
local rules = Config :: any

local effects: { [string]: Effect } = {
	UfoRain = UfoRain,
	RadStorm = RadStorm,
}

local state: EventSchedule.State
-- Evento com os efeitos ligados.
local running: Effect? = nil

local function publish()
	Workspace:SetAttribute("EventEndsAt", if state.EventId then state.PhaseEndsAt else nil)
	Workspace:SetAttribute("EventId", state.EventId)
	Workspace:SetAttribute("EventPhase", if state.EventId then state.Phase else nil)
end

local function tick()
	local now = Workspace:GetServerTimeNow()
	local change = EventSchedule.Step(state, rules, now, math.random)
	if change then
		publish()
		print(`[Eventos] {change}: {state.EventId or state.LastId}`)
	end
	if change == "Started" then
		running = effects[state.EventId :: string]
		if running then
			running.Start(state.PhaseEndsAt)
		end
	elseif change == "Ended" and running then
		running.Stop()
		running = nil
	end
	if running then
		running.Step(now)
	end
end

local EventService = {}

-- Debug: anuncia um evento agora. Falha se já há um anunciado ou em curso.
function EventService:Force(eventId: string, warningSeconds: number): boolean
	if not EventSchedule.Force(state, rules, eventId, Workspace:GetServerTimeNow(), warningSeconds) then
		return false
	end
	publish()
	return true
end

-- Debug: cancela o aviso ou encerra o evento em curso.
function EventService:Stop(): boolean
	if not EventSchedule.Stop(state, rules, Workspace:GetServerTimeNow(), math.random()) then
		return false
	end
	publish()
	return true
end

function EventService:Describe(): string
	local now = Workspace:GetServerTimeNow()
	if state.EventId then
		local phase = if state.Phase == "Warning" then "começa" else "termina"
		local left = math.max(0, math.ceil(state.PhaseEndsAt - now))
		return `{Config.ById[state.EventId].DisplayName} {phase} em {left} s`
	end
	return `nenhum evento; o próximo começa em {math.ceil(state.NextStartAt - now)} s`
end

function EventService:Init()
	state = EventSchedule.new(rules, Workspace:GetServerTimeNow(), math.random())
end

function EventService:Start()
	while true do
		task.wait(Config.TickSeconds)
		tick()
	end
end

return EventService
