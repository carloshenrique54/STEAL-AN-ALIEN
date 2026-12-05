--!strict
-- Quanto dura a apresentação de quem tem roteiro próprio (client/Effects/Appearances). O servidor
-- soma esse tempo ao que o alien fica fora, e a fuga só começa depois dela.

local Seconds: { [string]: number } = {
	Zorp = 7.2,
}

return table.freeze(Seconds)
