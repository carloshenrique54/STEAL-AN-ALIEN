-- Executa todos os specs: lune run tests/run.luau

local process = require("@lune/process")
local Check = require("./lib/Check")

local specs = {
	"travel",
	"config",
	"data",
	"layout",
	"production",
	"hunt",
	"aim",
	"minigames",
	"backpack",
	"baits",
	"baitshop",
	"economy",
	"zones",
	"flee",
	"touchlayout",
	"mutation",
	"steal",
	"events",
	"tutorial",
	"intro",
	"settings",
	"map",
	"relief",
	"intrusion",
	"merchants",
	"loadout",
	"alienrig",
	"watch",
	"movement",
	"huntermoves",
	"actionfx",
	"npcmoves",
	"shoplayout",
	"shoproutine",
	"weakkeys",
}

for _, name in specs do
	print(`• {name}`)
	local before = Check.failures
	local ok, err = pcall(require(`./{name}.spec`))
	if not ok then
		Check.failures += 1
		print(`  ERRO: {err}`)
	elseif Check.failures == before then
		print("  ok")
	end
end

print(`\n{Check.passes} verificações ok, {Check.failures} falhas`)
process.exit(if Check.failures > 0 then 1 else 0)
