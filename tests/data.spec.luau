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

	local future = Template.Create()
	future.Version = Migrations.CURRENT_VERSION + 1
	Check.that(Migrations.Run(future) == false, "perfil de versão futura é recusado")
	Check.that(future.Version == Migrations.CURRENT_VERSION + 1, "perfil futuro não é alterado")
end
