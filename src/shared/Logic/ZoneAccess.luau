--!strict
-- Regras puras das credenciais de zona (testáveis no Lune).

-- Mesmo formato de Config/Zones.Zone (declarado aqui para a lógica seguir pura).
export type Zone = {
	Id: string,
	DisplayName: string,
	Inner: any,
	Outer: any,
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

-- Zona onde o jogador está sem poder: ele está para dentro da cerca de uma zona sem a
-- credencial. `radius` é a distância até o centro e `limitOf` dá o raio da cerca naquela direção.
-- Com várias cercas, vale a de fora (a maior); nil = está onde pode.
function ZoneAccess.Trespass(
	zones: { Zone },
	owned: Owned,
	radius: number,
	limitOf: (zone: Zone) -> number
): Zone?
	local found: Zone? = nil
	local widest = -math.huge
	for _, zone in zones do
		if not ZoneAccess.CanEnter(zone, owned) then
			local limit = limitOf(zone)
			if radius < limit and limit > widest then
				found, widest = zone, limit
			end
		end
	end
	return found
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
