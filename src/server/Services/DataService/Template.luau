--!strict
-- Perfil inicial de um jogador novo. Version deve ser igual a Migrations.CURRENT_VERSION.

local Template = {}

function Template.Create()
	return {
		Version = 6,
		Gosma = 0,
		NextAlienId = 1,
		Aliens = {},
		Chambers = {},
		ChamberCollectedAt = {},
		Backpack = {},
		BaitStock = {},
		Restock = {},
		Gadgets = {},
		Sealed = {},
		BaseLevel = 1,
		Upgrades = {
			Harpoon = 1,
			Detector = 1,
			Backpack = 1,
			DoorLock = 1,
			SealedChamber = 1,
		},
		RobbedBy = {},
		ShieldUntil = 0,
		Credentials = {},
		Catalog = {},
		Tutorial = {
			Step = "Hunt",
			MutationUsed = false,
		},
		IntroSeen = false,
		Loadout = {
			Tool = "Harpoon",
			ToolColor = "Cyan",
			Pack = "Tank",
			PackColor = "Orange",
			Watch = "Classic",
			WatchColor = "Cyan",
			Chosen = false,
		},
		Encounters = {},
		Settings = {
			Volume = 100,
			Sound = true,
			CaptureSound = true,
			EffectSounds = true,
			DetectorSound = true,
			Animations = true,
		},
		PlaytimeSeconds = 0,
		LastSeen = 0,
		Stats = {
			Captures = 0,
			Steals = 0,
			Mutations = 0,
		},
	}
end

return Template
