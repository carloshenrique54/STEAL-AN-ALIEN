--!strict
-- Zona restrita (Config/Zones): os portões deixam qualquer um passar, mas quem está do lado de
-- dentro sem a credencial dispara o alarme e é alvejado por soldados invencíveis até sair ou cair.
-- Studs e segundos; valores preliminares.

return table.freeze({
	-- Quanto para dentro da cerca o jogador precisa estar para contar (encostar não conta).
	Tolerance = 2,
	-- O alarme toca e os soldados descem: dá tempo de voltar.
	WarnSeconds = 2.5,
	-- Depois disso, um tiro a cada intervalo.
	ShotSeconds = 0.45,
	-- Vida tirada por tiro (o boneco tem 100): cai em pouco mais de 2 s de tiros.
	Damage = 17,
	TickSeconds = 0.1,

	-- Só visual (cliente).
	Soldiers = 4,
	Distance = 14,
	DropHeight = 40,
	RunSpeed = 26,
})
