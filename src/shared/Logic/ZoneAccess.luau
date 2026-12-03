--!strict
-- Regras puras das credenciais de zona (testáveis no Lune).

-- Mesmo formato de Config/Zones.Zone (declarado aqui para a lógica seguir pura).
export type Zone = {
	Id: string,
	DisplayName: string,
	InnerRadius: number,
	OuterRadius: number,
	MaxRarity: string,
	Active: boolean,
	Spots: number,
	CredentialName: string?,
	CredentialCost: number?,
	Requires: string?,
	FenceColor: string?,
}

export type Owned = { [string]: boolean }

local ZoneAccess = {}

-- Pode caçar/entrar na zona? Zonas sem credencial são livres.
function ZoneAccess.CanEnter(zone: Zone, owned: Owned): boolean
	return zone.CredentialCost == nil or owned[zone.Id] == true
end

-- Raio da cerca que barra quem está a `radius` do centro; nil se pode ficar ali.
-- Com várias cercas barrando, vale a de fora (a maior).
function ZoneAccess.BlockingRadius(zones: { Zone }, owned: Owned, radius: number): number?
	local blocking: number? = nil
	for _, zone in zones do
		if not ZoneAccess.CanEnter(zone, owned) and radius < zone.OuterRadius then
			if blocking == nil or zone.OuterRadius > blocking then
				blocking = zone.OuterRadius
			end
		end
	end
	return blocking
end

-- Ponto logo do lado de fora da cerca, na mesma direção a partir do centro.
function ZoneAccess.PushOut(x: number, z: number, fenceRadius: number, margin: number): (number, number)
	local length = math.sqrt(x * x + z * z)
	if length < 1e-6 then
		return fenceRadius + margin, 0
	end
	local scale = (fenceRadius + margin) / length
	return x * scale, z * scale
end

-- Por que a credencial não pode ser comprada: "Free" (zona sem cerca), "Owned" (já tem) ou
-- "Requires" (falta a credencial anterior). nil = pode comprar.
function ZoneAccess.PurchaseBlock(zone: Zone, owned: Owned): ("Free" | "Owned" | "Requires")?
	if zone.CredentialCost == nil then
		return "Free"
	end
	if owned[zone.Id] then
		return "Owned"
	end
	if zone.Requires and not owned[zone.Requires] then
		return "Requires"
	end
	return nil
end

return ZoneAccess
