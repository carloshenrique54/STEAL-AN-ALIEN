-- Template do perfil e migrações.

local Check = require("./lib/Check")
local Template = require("../src/server/Services/DataService/Template")
local Migrations = require("../src/server/Services/DataService/Migrations")

return function()
	local a = Template.Create()
	local b = Template.Create()
	Check.that(a ~= b and a.Aliens ~= b.Aliens, "Template.Create devolve cópias independentes")
	Check.that(a.Version == Migrations.CURRENT_VERSION, "versão do template igual à atual")

	local current = Template.Create()
	Check.that(Migrations.Run(current) == true, "perfil atual é aceito")
	Check.that(current.Version == Migrations.CURRENT_VERSION, "versão mantida")

	local legacy = Template.Create() :: any
	legacy.Version = nil
	Check.that(Migrations.Run(legacy) == true, "perfil sem versão é aceito")

	-- Um perfil da v4 ganha os campos da Etapa 7 sem perder o que tinha.
	local v4 = Template.Create() :: any
	v4.Version = 4
	v4.Upgrades = { Harpoon = 3, Detector = 1, Backpack = 2 }
	v4.RobbedBy = nil
	v4.ShieldUntil = nil
	Check.that(Migrations.Run(v4) == true, "perfil v4 é aceito")
	Check.that(v4.Upgrades.Harpoon == 3 and v4.Upgrades.Backpack == 2, "v5 mantém o equipamento")
	Check.that(
		v4.Upgrades.DoorLock == 1 and v4.Upgrades.SealedChamber == 1,
		"v5 começa a segurança no nível 1"
	)
	Check.that(type(v4.RobbedBy) == "table" and v4.ShieldUntil == 0, "v5 sem roubos nem escudo")

	local future = Template.Create()
	future.Version = Migrations.CURRENT_VERSION + 1
	Check.that(Migrations.Run(future) == false, "perfil de versão futura é recusado")
	Check.that(future.Version == Migrations.CURRENT_VERSION + 1, "perfil futuro não é alterado")
end
