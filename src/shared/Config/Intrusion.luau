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

	-- Pedaço reto do muro (FenceBuilder e o teste do choque usam o mesmo desenho).
	SegmentLength = 15,
	-- Fiação elétrica no alto do muro: encostar nela mata. Alturas acima de Plots.GroundY; Reach é a
	-- distância, do eixo do muro até o centro do boneco, que já conta como encostar (a barreira
	-- invisível segura o corpo a pouco mais de 2 studs).
	Wire = table.freeze({
		Bottom = 20.5,
		Rows = table.freeze({ 22, 24, 26 }),
		Top = 26.6,
		Reach = 2.7,
	}),
	-- Meia altura do boneco, do centro aos pés e à cabeça.
	BodyBelow = 3,
	BodyAbove = 2.2,

	-- Só visual (cliente).
	Soldiers = 4,
	Distance = 14,
	DropHeight = 40,
	RunSpeed = 26,
	-- Nome do personagem R15 que o servidor monta (server/Guards/SoldierTemplate) e seu tamanho.
	Rig = "RestrictedSoldier",
	RigScale = 1.12,
	-- Itens do catálogo do Roblox: farda camuflada (camisa e calça do mesmo criador verificado,
	-- Thinking Project) e capacete militar (Shadow Revenants, verificado).
	Outfit = table.freeze({
		Shirt = 10691673108,
		Pants = 10692728263,
		Helmet = 95991029994713,
	}),
	-- Malha do "US Military Top Secret Experimental Jetpack", do próprio Roblox (31314966).
	Jetpack = table.freeze({
		Mesh = "rbxassetid://30643517",
		Texture = "rbxassetid://30643565",
	}),
	-- Quanto dura a decolagem quando o alarme acaba.
	TakeOffSeconds = 1.4,
	-- Animações padrão do próprio Roblox; a de corrida é feita para 16 studs/s.
	IdleAnimation = "rbxassetid://507766388",
	RunAnimation = "rbxassetid://913376220",
	HoldAnimation = "rbxassetid://507768375",
	RunAnimationSpeed = 1.5,
})
