--!strict
-- O dia de cada mercador dentro da própria loja (só visual). Pontos {x, z} no chão da loja
-- (Logic/ShopLayout). Todo caminho sai do meio da loja (Hub), passa pelos pontos de Via e chega em
-- At; assim ele nunca atravessa móvel. Face é para onde olha enquanto faz a atividade
-- (Logic/NpcMoves), e Prop o que leva na mão (client/Effects/ShopProps).

type Spot = { Via: { { number } }?, At: { number }, Face: { number } }
type Stop = { Spot: string, Activity: string, Seconds: number, Prop: string? }
type Routine = { Hub: { number }, Floats: boolean?, Spots: { [string]: Spot }, Stops: { Stop } }

local routines: { [string]: Routine } = {
	Sucateiro = {
		Hub = { 0, 1.4 },
		Spots = {
			Counter = { At = { 0, -0.5 }, Face = { 0, -10 } },
			Anvil = { At = { 4, 1.3 }, Face = { 6, 1.3 } },
			Bench = { At = { -1.5, 3.6 }, Face = { -1.5, 6 } },
			Pile = { Via = { { -4, 1.8 } }, At = { -6.8, 1.8 }, Face = { -10, 3 } },
			Scale = {
				Via = { { 4.2, -0.6 }, { 6.3, -0.8 }, { 6.4, -4.8 } },
				At = { 6.8, -5 },
				Face = { 9, -5 },
			},
		},
		Stops = {
			{ Spot = "Anvil", Activity = "Hammer", Seconds = 9, Prop = "Hammer" },
			{ Spot = "Counter", Activity = "Serve", Seconds = 5 },
			{ Spot = "Pile", Activity = "Sort", Seconds = 6, Prop = "Junk" },
			{ Spot = "Bench", Activity = "Tinker", Seconds = 7, Prop = "Wrench" },
			{ Spot = "Scale", Activity = "Weigh", Seconds = 5, Prop = "Junk" },
			{ Spot = "Counter", Activity = "Wipe", Seconds = 4 },
		},
	},
	Cometa = {
		Hub = { 0, 1 },
		Spots = {
			Counter = { At = { 0, -0.9 }, Face = { 0, -10 } },
			Shelf = { At = { 0, 5.6 }, Face = { 0, 9 } },
			Register = { At = { 3.6, -0.6 }, Face = { 4.2, -3 } },
			Barrel = { Via = { { 4, -0.2 } }, At = { 6.6, -1.4 }, Face = { 9.2, -1 } },
			Tank = { Via = { { -4, -0.2 } }, At = { -6.6, -1.4 }, Face = { -9.2, -1 } },
			Floor = { At = { 0, 2.6 }, Face = { 0, -10 } },
		},
		Stops = {
			{ Spot = "Shelf", Activity = "Jar", Seconds = 7, Prop = "Jar" },
			{ Spot = "Counter", Activity = "Serve", Seconds = 5 },
			{ Spot = "Barrel", Activity = "Stir", Seconds = 6, Prop = "Ladle" },
			{ Spot = "Register", Activity = "Count", Seconds = 6, Prop = "Coin" },
			{ Spot = "Tank", Activity = "Feed", Seconds = 5, Prop = "Food" },
			{ Spot = "Floor", Activity = "Dance", Seconds = 6 },
		},
	},
	Colecionador = {
		Hub = { 0, 0.8 },
		Spots = {
			Counter = { At = { 0, -0.8 }, Face = { 0, -10 } },
			Right = { Via = { { 4.6, 0.4 } }, At = { 6.4, -0.4 }, Face = { 8.4, -2.6 } },
			Back = { At = { -4.2, 1.8 }, Face = { -5.4, 3.8 } },
			Left = { Via = { { -4.6, 0.4 } }, At = { -6.6, -0.4 }, Face = { -8.4, -2.6 } },
			Middle = { At = { 1.6, 2.8 }, Face = { 3, -10 } },
		},
		Stops = {
			{ Spot = "Right", Activity = "Inspect", Seconds = 8, Prop = "Lens" },
			{ Spot = "Back", Activity = "Polish", Seconds = 7, Prop = "Cloth" },
			{ Spot = "Counter", Activity = "Serve", Seconds = 6 },
			{ Spot = "Left", Activity = "Notes", Seconds = 7, Prop = "Notebook" },
			{ Spot = "Middle", Activity = "Ponder", Seconds = 5 },
		},
	},
	Cosmico = {
		Hub = { 0, 1 },
		Floats = true,
		Spots = {
			Counter = { At = { 0, -0.6 }, Face = { 0, -10 } },
			Left = { At = { -5.2, -1.4 }, Face = { -7.4, -2.6 } },
			Right = { At = { 5.2, -1.4 }, Face = { 7.4, -2.6 } },
			Back = { At = { 0, 4.6 }, Face = { 0, -10 } },
		},
		Stops = {
			{ Spot = "Left", Activity = "Charge", Seconds = 6 },
			{ Spot = "Counter", Activity = "Juggle", Seconds = 7, Prop = "Orbs" },
			{ Spot = "Right", Activity = "Charge", Seconds = 6 },
			{ Spot = "Back", Activity = "Meditate", Seconds = 9 },
			{ Spot = "Counter", Activity = "Serve", Seconds = 5 },
		},
	},
}

return table.freeze({
	WalkSpeed = 4.5,
	-- Quando precisa alcançar o horário ou atender alguém.
	HurrySpeed = 7.5,
	-- Studs por ciclo de passos nessa velocidade.
	Stride = 5,
	TurnSeconds = 0.24,
	BlendSeconds = 0.45,
	-- Parada com menos que isto pela frente não vale a viagem: o mercador espera a próxima.
	WorthSeconds = 2,
	Glide = table.freeze({ Seconds = 0.14, StartSpeed = 1, StopSpeed = 0.6, StopAfter = 0.12 }),
	Routines = routines,
})
