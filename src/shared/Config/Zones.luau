--!strict
-- Zonas de caçada (GDD seção 9), uma dentro da outra em volta do centro do mapa: a Cratera no
-- meio, o Cânion em volta dela e o Deserto até a frente das bases (ver Plots). Os contornos são
-- irregulares (Logic/Shape). MaxRarity: sorteio acima disso vira a própria MaxRarity.
-- Zona com CredentialCost é cercada e tem portões: quem entra sem a credencial dispara o alarme
-- (Config/Intrusion). Requires = credencial que precisa ser comprada antes.

-- Mesmo formato de Logic/Shape (declarado aqui para a Config não depender de módulos).
export type Wave = { Lobes: number, Amplitude: number, Degrees: number }
export type Profile = { Radius: number, Waves: { Wave }? }

export type Zone = {
	Id: string,
	DisplayName: string,
	Inner: Profile,
	Outer: Profile,
	MaxRarity: string,
	Active: boolean,
	-- Quantos esconderijos a zona mantém (a soma não passa de Hunt.MaxSpots).
	Spots: number,
	CredentialName: string?,
	CredentialCost: number?,
	Requires: string?,
	-- Cor da cerca (hex).
	FenceColor: string?,
}

local function profile(radius: number, waves: { Wave }?): Profile
	return table.freeze({ Radius = radius, Waves = waves })
end

local function wave(lobes: number, amplitude: number, degrees: number): Wave
	return table.freeze({ Lobes = lobes, Amplitude = amplitude, Degrees = degrees })
end

local craterWaves = table.freeze({ wave(3, 8, 20), wave(5, 5, 70) })
local canyonWaves = table.freeze({ wave(3, 13, 250), wave(5, 8, 15) })

local list: { Zone } = {
	{
		Id = "Desert",
		DisplayName = "Deserto Rachado",
		-- Começa 44 studs depois da cerca do Cânion: no meio ficam as dunas.
		Inner = profile(284, canyonWaves),
		-- Recua diante de cada base (ângulos múltiplos de 45°) e avança entre elas.
		Outer = profile(500, table.freeze({ wave(8, -45, 0), wave(3, 6, 40) })),
		MaxRarity = "Rare",
		Active = true,
		Spots = 22,
	},
	{
		Id = "Canyon",
		DisplayName = "Cânion do Impacto",
		-- Depois da borda de pedra da Cratera (Config/Map.Rim).
		Inner = profile(136, craterWaves),
		Outer = profile(240, canyonWaves),
		MaxRarity = "Legendary",
		Active = true,
		Spots = 12,
		CredentialName = "Credencial Azul",
		CredentialCost = 50_000,
		FenceColor = "#2E8BFF",
	},
	{
		Id = "Crater",
		DisplayName = "Cratera do OVNI",
		-- No meio está a nave cravada (Config/Map.Wreck).
		Inner = profile(30),
		Outer = profile(112, craterWaves),
		MaxRarity = "Secret",
		Active = true,
		Spots = 6,
		CredentialName = "Credencial Vermelha",
		CredentialCost = 2_000_000,
		Requires = "Canyon",
		FenceColor = "#FF3B4E",
	},
}

local byId: { [string]: Zone } = {}
for _, zone in list do
	byId[zone.Id] = table.freeze(zone)
end

return table.freeze({
	List = table.freeze(list),
	ById = table.freeze(byId),
	-- Os 4 portões de cada cerca, entre as bases: nenhuma fica mais longe de um portão que as
	-- outras. As entradas da borda da Cratera ficam nos mesmos ângulos.
	GateDegrees = table.freeze({ 22.5, 112.5, 202.5, 292.5 }),
	GateWidth = 26,
})
