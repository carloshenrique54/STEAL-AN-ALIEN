--!strict
-- Migrações do formato salvo. Para mudar o formato:
-- 1. suba CURRENT_VERSION;
-- 2. adicione steps[nova versão] convertendo da versão anterior;
-- 3. atualize Template.Version e shared/Types.
-- Campos novos com valor padrão não precisam de passo: Profile:Reconcile() preenche.

local Migrations = {}

Migrations.CURRENT_VERSION = 6

local steps: { [number]: (data: any) -> () } = {
	-- v2 (Etapa 3): horário de recolhimento por câmara. Aliens já nas câmaras começam a
	-- produzir a partir de agora, para não gerar Gosma retroativa.
	[2] = function(data)
		local collected = {}
		local now = os.time()
		for slot in data.Chambers or {} do
			collected[slot] = now
		end
		data.ChamberCollectedAt = collected
	end,
	-- v3 (Etapa 4c): Mochila de Contenção.
	[3] = function(data)
		data.Backpack = data.Backpack or {}
	end,
	-- v4 (Etapa 4e): estoque de iscas compradas na loja.
	[4] = function(data)
		data.BaitStock = data.BaitStock or {}
	end,
	-- v5 (Etapa 7): melhorias de segurança, roubos sofridos e escudo pós-roubo.
	[5] = function(data)
		if data.Upgrades then
			data.Upgrades.DoorLock = data.Upgrades.DoorLock or 1
			data.Upgrades.SealedChamber = data.Upgrades.SealedChamber or 1
		end
		data.RobbedBy = data.RobbedBy or {}
		data.ShieldUntil = data.ShieldUntil or 0
	end,
	-- v6 (Etapa 9): primeira experiência. Quem já jogou não refaz o tutorial nem ganha a
	-- mutação grátis de novato.
	[6] = function(data)
		local played = (data.Stats ~= nil and (data.Stats.Captures or 0) > 0)
			or (data.Aliens ~= nil and next(data.Aliens) ~= nil)
			or (data.PlaytimeSeconds or 0) >= 300
		data.Tutorial = { Step = if played then "Done" else "Hunt", MutationUsed = played }
	end,
}

-- Retorna false se os dados vierem de uma versão mais nova que este código
-- (ex.: rollback de servidor); nesse caso o perfil não deve ser alterado.
function Migrations.Run(data: any): boolean
	local version = if type(data.Version) == "number" then data.Version else Migrations.CURRENT_VERSION
	if version > Migrations.CURRENT_VERSION then
		return false
	end
	while version < Migrations.CURRENT_VERSION do
		version += 1
		local step = steps[version]
		if step then
			step(data)
		end
	end
	data.Version = version
	return true
end

return Migrations
