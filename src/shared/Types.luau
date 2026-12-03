--!strict
-- Formato dos dados salvos do jogador. Qualquer mudança aqui exige subir a versão
-- em DataService/Template e adicionar um passo em DataService/Migrations.

export type AlienRecord = {
	Species: string,
	Mutation: string?,
	CapturedAt: number,
}

export type PlayerData = {
	Version: number,
	Gosma: number,
	NextAlienId: number,
	-- [alienId] = registro do alien
	Aliens: { [string]: AlienRecord },
	-- [slot da câmara, como string] = alienId
	Chambers: { [string]: string },
	-- [slot da câmara, como string] = os.time() do último recolhimento (produção por horário)
	ChamberCollectedAt: { [string]: number },
	-- alienIds dos aliens na Mochila de Contenção (continuam em Aliens, fora das câmaras)
	Backpack: { string },
	-- [baitId] = quantidade de iscas compradas e ainda não usadas
	BaitStock: { [string]: number },
	-- [gadgetId] = true para aparelhos comprados na loja (Config/Gadgets)
	Gadgets: { [string]: boolean },
	-- [alienId] = true para aliens em Câmara Selada
	Sealed: { [string]: boolean },
	BaseLevel: number,
	Upgrades: {
		Harpoon: number,
		Detector: number,
		Backpack: number,
	},
	-- [zoneId] = true
	Credentials: { [string]: boolean },
	-- [speciesId] = { [mutationId ou "Normal"] = true }
	Catalog: { [string]: { [string]: boolean } },
	PlaytimeSeconds: number,
	LastSeen: number,
	Stats: {
		Captures: number,
		Steals: number,
		Mutations: number,
	},
}

return nil
