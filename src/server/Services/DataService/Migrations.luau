--!strict
-- Migrações do formato salvo. Para mudar o formato:
-- 1. suba CURRENT_VERSION;
-- 2. adicione steps[nova versão] convertendo da versão anterior;
-- 3. atualize Template.Version e shared/Types.
-- Campos novos com valor padrão não precisam de passo: Profile:Reconcile() preenche.

local Migrations = {}

Migrations.CURRENT_VERSION = 1

local steps: { [number]: (data: any) -> () } = {
	-- [2] = function(data) ... end,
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
