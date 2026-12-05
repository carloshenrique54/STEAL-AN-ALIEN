--!strict
-- Roteiro de aparição próprio de cada espécie; quem não tem um aparece direto.

local AlienAct = require(script.Parent.Parent.State.AlienAct)
local Zorp = require(script.Zorp)

export type Stage = {
	Body: BasePart,
	-- Onde o corpo fica quando a cena acaba.
	Home: CFrame,
	-- Peças locais da cena, apagadas quando ela termina ou é interrompida.
	Props: Folder,
	Calm: boolean,
}

export type Appearance = AlienAct.Script & {
	Update: (stage: Stage, time: number, passed: (at: number) -> boolean) -> (),
}

local BySpecies: { [string]: Appearance } = {
	Zorp = Zorp :: any,
}

return BySpecies
