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
	-- [mercadorId] = ciclo de estoque e quanto de cada isca já comprou nele
	Restock: { [string]: { Cycle: number, Bought: { [string]: number } } },
	-- [gadgetId] = true para aparelhos comprados na loja (Config/Gadgets)
	Gadgets: { [string]: boolean },
	-- [alienId] = true para aliens em Câmara Selada
	Sealed: { [string]: boolean },
	BaseLevel: number,
	Upgrades: {
		Harpoon: number,
		Detector: number,
		Backpack: number,
		DoorLock: number,
		SealedChamber: number,
	},
	-- [userId do ladrão, como string] = os.time() do último roubo bem-sucedido contra este jogador
	RobbedBy: { [string]: number },
	-- os.time() até quando a porta fica trancada pelo escudo pós-roubo
	ShieldUntil: number,
	-- [zoneId] = true
	Credentials: { [string]: boolean },
	-- [speciesId] = { [mutationId ou "Normal"] = true }
	Catalog: { [string]: { [string]: boolean } },
	-- Primeira experiência: passo atual (Logic/Tutorial) e se a mutação grátis já foi usada.
	Tutorial: {
		Step: string,
		MutationUsed: boolean,
	},
	-- Já saiu do menu alguma vez (a abertura não toca de novo sozinha).
	IntroSeen: boolean,
	-- Aparência da ferramenta de captura, da mochila e do relógio (Config/Loadout); Chosen depois da
	-- primeira confirmação.
	Loadout: {
		Tool: string,
		ToolColor: string,
		Pack: string,
		PackColor: string,
		Watch: string,
		WatchColor: string,
		Chosen: boolean,
	},
	-- Espécies cuja cena de primeiro encontro o jogador já viu.
	Encounters: { [string]: boolean },
	-- Tela de configurações (Config/Settings).
	Settings: {
		Animations: boolean,
		Volume: number,
		Sound: boolean,
		CaptureSound: boolean,
		EffectSounds: boolean,
		DetectorSound: boolean,
	},
	PlaytimeSeconds: number,
	LastSeen: number,
	Stats: {
		Captures: number,
		Steals: number,
		Mutations: number,
	},
}

return nil
