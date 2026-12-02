--!strict
-- Todas as remotes do jogo. Direction: "ToClient" (servidor → cliente) ou "ToServer"
-- (intenção do cliente). Remotes ToServer têm Validators (um por argumento, na ordem) e
-- MaxPerSecond; o servidor descarta o que não passar.

local Validators = require(script.Parent.Validators)

export type Definition = {
	Direction: "ToClient" | "ToServer",
	Validators: { Validators.Validator }?,
	MaxPerSecond: number?,
}

local definitions: { [string]: Definition } = {
	-- Resposta dos comandos de debug, mostrada no chat do jogador.
	DebugMessage = { Direction = "ToClient" },
}

return table.freeze(definitions)
