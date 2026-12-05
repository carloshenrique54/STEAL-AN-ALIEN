-- Tabela com chave fraca perde a entrada de uma Instance ainda viva (a animação recomeçava no
-- meio). O código do jogo usa shared/Util/InstanceMemory.

local fs = require("@lune/fs")
local Check = require("./lib/Check")

return function()
	local found = {}
	local function walk(path: string)
		for _, name in fs.readDir(path) do
			local full = `{path}/{name}`
			if fs.isDir(full) then
				if name ~= "Vendor" then
					walk(full)
				end
			elseif string.find(fs.readFile(full), '__mode = "k', 1, true) then
				table.insert(found, full)
			end
		end
	end
	walk("src")
	Check.that(#found == 0, `sem tabela de chave fraca: {table.concat(found, ", ")}`)
end
