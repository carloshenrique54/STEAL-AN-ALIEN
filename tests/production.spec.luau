-- Produção por horário e formatação de números.

local Check = require("./lib/Check")
local Production = require("../src/shared/Logic/Production")
local Format = require("../src/shared/Util/Format")

return function()
	local cap = 1800

	Check.near(Production.GosmaPerSecond(2, nil), 2, "sem mutação usa a produção da espécie")
	Check.near(Production.GosmaPerSecond(2, 3), 6, "mutação multiplica a produção")

	Check.near(Production.Accrued(2, 100, 160, cap), 120, "60 s a 2/s")
	Check.near(Production.Accrued(2, 100, 100, cap), 0, "recém-coletada não acumula")
	Check.near(Production.Accrued(2, 100, 100 + cap * 10, cap), 2 * cap, "respeita o teto de 30 min")
	Check.near(Production.Accrued(2, 500, 100, cap), 0, "relógio para trás não gera valor negativo")

	Check.near(Production.SecondsUntilFull(0, 600, cap), 1200, "falta para encher")
	Check.near(Production.SecondsUntilFull(0, cap * 2, cap), 0, "já cheia")

	Check.that(Format.Number(0) == "0", "0")
	Check.that(Format.Number(999) == "999", "999")
	Check.that(Format.Number(999.9) == "999", "trunca, não arredonda")
	Check.that(Format.Number(1000) == "1K", "1K")
	Check.that(Format.Number(1500) == "1,5K", "1,5K")
	Check.that(Format.Number(2_300_000) == "2,3M", "2,3M")
	Check.that(Format.Number(4_100_000_000) == "4,1B", "4,1B")
	Check.that(Format.Number(1e12) == "1T", "1T")
	Check.that(Format.Number(5e9) == "5B", "5B")
	Check.that(Format.Number(-1500) == "-1,5K", "negativo")
	Check.that(Format.Duration(125) == "2:05", "duração")
	Check.that(Format.Upper("Cósmico") == "CÓSMICO", "maiúsculas com acento")
	Check.that(Format.Upper("ação") == "AÇÃO", "cedilha e til")
end
