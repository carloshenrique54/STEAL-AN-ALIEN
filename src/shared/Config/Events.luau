--!strict
-- Eventos de servidor (GDD seção 11): um por vez, a cada 10 a 12 minutos, anunciado 15 s antes
-- com sirene e contagem. O MVP tem a Chuva de OVNIs e a Tempestade Radioativa.
-- Color em hex para manter o módulo puro (testável no Lune).

export type Event = {
	Id: string,
	DisplayName: string,
	-- Duração do evento, depois do aviso.
	Seconds: number,
	Color: string,
	-- Frases curtas na faixa: durante o aviso e durante o evento.
	WarningHint: string,
	Hint: string,
	-- Nome usado no comando de debug /evento.
	Command: string,
}

local list: { Event } = {
	{
		Id = "UfoRain",
		DisplayName = "Chuva de OVNIs",
		Seconds = 90,
		Color = "#5FE8FF",
		WarningHint = "A Cratera vai abrir: vá para o centro!",
		Hint = "Cratera aberta! Cápsulas com aliens, Raro+ em dobro.",
		Command = "ovnis",
	},
	{
		Id = "RadStorm",
		DisplayName = "Tempestade Radioativa",
		Seconds = 60,
		Color = "#7CFF3C",
		WarningHint = "Vêm aí raios sobre todos os aliens.",
		Hint = "Raios verdes podem mutar aliens de graça!",
		Command = "tempestade",
	},
}

local byId: { [string]: Event } = {}
for _, event in list do
	byId[event.Id] = table.freeze(event)
end

return table.freeze({
	-- Do começo de um evento ao começo do próximo (o primeiro conta da abertura do servidor).
	IntervalMinSeconds = 600,
	IntervalMaxSeconds = 720,
	WarningSeconds = 15,
	TickSeconds = 0.5,
	List = table.freeze(list),
	ById = table.freeze(byId),

	Ufo = table.freeze({
		-- Onde as cápsulas caem, e as cercas que caem durante o evento (o Cânion é o caminho).
		-- Quem não tem a credencial só pode arpoar os aliens das cápsulas, não os das rochas.
		Zone = "Crater",
		OpenZones = table.freeze({ "Canyon", "Crater" }),
		DropIntervalSeconds = 4,
		FallSeconds = 2,
		-- Nenhuma cápsula nos últimos segundos: ninguém teria tempo de chegar.
		LastDropMarginSeconds = 8,
		MaxCapsules = 12,
		CapsuleOutsideSeconds = 25,
		-- "Chance de Rare ou melhor dobrada". O Secret, que as iscas comuns não soltam, entra aqui.
		Multipliers = table.freeze({ Rare = 2, Epic = 2, Legendary = 2, Mythic = 2, Secret = 2 }),
		-- Fora da nave cravada no meio.
		LandingInnerRadius = 34,
		LandingOuterRadius = 90,
		-- Voo do OVNI em volta do centro da Cratera.
		FlightRadius = 45,
		FlightHeight = 70,
		FlightLapSeconds = 24,
		-- Depois do fim, quanto a cerca ainda fica aberta para quem não tem a credencial sair.
		CloseGraceSeconds = 10,
	}),

	Storm = table.freeze({
		-- Cada alien (solto ou em câmara) é atingido uma vez e tem esta chance de ganhar mutação.
		MutationChance = 0.15,
		-- Os raios acabam um pouco antes do fim do evento.
		EndMarginSeconds = 3,
		-- Raios de enfeite, só no cliente.
		AmbientBoltSeconds = 0.8,
		AmbientBoltRadius = 90,
	}),
})
