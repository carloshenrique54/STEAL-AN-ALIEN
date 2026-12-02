--!strict
-- Regras puras da loja de iscas (testáveis no Lune).

local BaitShop = {}

export type Purchase = {
	-- Quantas iscas serão de fato compradas (0 se nada puder ser comprado).
	Count: number,
	Cost: number,
	-- Por que comprou menos que o pedido: "Poor" (sem Gosma) ou "Full" (estoque cheio).
	Limit: ("Poor" | "Full")?,
}

-- Compra o máximo possível até `wanted`, respeitando a Gosma e o estoque máximo.
function BaitShop.Plan(
	gosma: number,
	stock: number,
	price: number,
	wanted: number,
	maxStock: number
): Purchase
	local room = math.max(0, maxStock - stock)
	local affordable = if price > 0 then math.floor(math.max(0, gosma) / price) else wanted
	local count = math.min(wanted, room, affordable)
	local limit: ("Poor" | "Full")? = nil
	if count < wanted then
		limit = if room <= affordable then "Full" else "Poor"
	end
	return { Count = count, Cost = count * price, Limit = limit }
end

return BaitShop
