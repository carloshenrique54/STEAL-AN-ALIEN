-- As lojas: cabem no terreno reservado, deixam a frente livre e o balcão no lugar.

local Check = require("./lib/Check")
local Map = require("../src/shared/Config/Map")
local Merchants = require("../src/shared/Config/Merchants")
local ShopLayout = require("../src/shared/Logic/ShopLayout")

local MAX_PIECES = 270

return function()
	local radius = Map.Relief.StallRadius
	for id in Merchants.ById do
		Check.that(table.find(ShopLayout.Ids, id) ~= nil, `{id} tem loja própria`)
		local shop = ShopLayout.Build(id)
		Check.that(#shop.Pieces <= MAX_PIECES, `{id}: {#shop.Pieces} peças`)
		local counter = false
		local outside, blocking, onKeeper = {}, {}, {}
		for _, piece in shop.Pieces do
			counter = counter or piece.Name == "Counter"
			local x, y, z = piece.At[1], piece.At[2], piece.At[3]
			if math.sqrt(x * x + z * z) > radius then
				table.insert(outside, piece.Name)
			end
			-- A chegada do teleporte e do jogador: nada sólido e alto na frente do balcão.
			if piece.Solid and y > 1 and math.abs(x) < 4 and z < -5.5 then
				table.insert(blocking, piece.Name)
			end
			if
				piece.Solid
				and y > 1
				and math.abs(x - shop.Keeper[1]) < 1.5
				and math.abs(z - shop.Keeper[3]) < 1
			then
				table.insert(onKeeper, piece.Name)
			end
		end
		Check.that(counter, `{id} tem balcão`)
		-- A torre vai do chão ao losango, e o tapete não fica no ar.
		local tower, floating = 0, {}
		for _, piece in shop.Pieces do
			if string.sub(piece.Name, 1, 5) == "Tower" and piece.At[2] < 2 then
				tower += 1
			end
			if string.sub(piece.Name, 1, 6) == "Carpet" and piece.At[2] - piece.Size[2] / 2 > 0.05 then
				table.insert(floating, piece.Name)
			end
		end
		Check.that(tower > 0, `{id} tem torre no chão`)
		Check.that(shop.Beacon[2] > 20, `{id}: o facho sai do alto`)
		Check.that(#floating == 0, `{id}: tapete no chão`)
		Check.that(#outside == 0, `{id} cabe no terreno: {table.concat(outside, ", ")}`)
		Check.that(#blocking == 0, `{id} deixa a frente livre: {table.concat(blocking, ", ")}`)
		Check.that(#onKeeper == 0, `{id} deixa o lugar do mercador: {table.concat(onKeeper, ", ")}`)
	end
	Check.that(#ShopLayout.Build("Colecionador").Displays == 3, "uma redoma por alien procurado")
end
