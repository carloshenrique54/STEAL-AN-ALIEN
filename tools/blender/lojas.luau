-- Exporta as lojas (Logic/ShopLayout) para a prévia no Blender:
-- lune run tools/blender/lojas.luau && blender -b -P tools/blender/lojas.py

local fs = require("@lune/fs")
local serde = require("@lune/serde")
local ShopLayout = require("../../src/shared/Logic/ShopLayout")

local shops = {}
for _, id in ShopLayout.Ids do
	shops[id] = ShopLayout.Build(id)
end
fs.writeDir("build/lojas")
fs.writeFile("build/lojas/lojas.json", serde.encode("json", shops))
print("build/lojas/lojas.json")
