--!strict
-- Cena do primeiro encontro com cada espécie solta na caçada (uma vez por jogador).

return table.freeze({
	-- A cena começa a esta distância; o servidor aceita com a folga (o alien corre).
	Distance = 40,
	ServerMargin = 20,
	Seconds = 3,
	-- O alien fica fora este tempo a mais, para a cena não custar a captura.
	ExtraSeconds = 3.5,
	Tips = table.freeze({
		Dorminhoco = "Dorme pesado. Puxe devagar, sem fazer barulho!",
		Corredor = "Corre sem parar. Puxe para o lado oposto!",
		Saltador = "Vive pulando. Puxe quando ele tocar o chão!",
		Brutamontes = "Dá trancos fortes. Pare quando o cabo ficar vermelho!",
		Teleportador = "Some e reaparece. Fique de olho!",
		Flutuante = "Voa alto. Mantenha o equilíbrio!",
	}) :: { [string]: string },
})
