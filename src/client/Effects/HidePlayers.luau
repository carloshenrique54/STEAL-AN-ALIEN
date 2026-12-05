--!strict
-- Some com os personagens de todos os jogadores, só nesta tela, enquanto uma cutscene dura.
-- `Update` vai a cada quadro, depois da câmera (que mexe na transparência do próprio personagem).

local Players = game:GetService("Players")

-- De quanto em quanto tempo procura peças novas (quem renasceu ou chegou).
local REFRESH_SECONDS = 0.5

export type Hidden = {
	Update: () -> (),
	Restore: () -> (),
}

local HidePlayers = {}

function HidePlayers.Start(): Hidden
	local parts: { [BasePart]: boolean } = {}
	-- O que foi desligado, com a forma de religar.
	local undo: { [Instance]: () -> () } = {}
	local nextRefresh = 0

	local function consider(item: Instance)
		if item:IsA("BasePart") then
			parts[item] = true
		elseif undo[item] then
			return
		elseif item:IsA("ParticleEmitter") or item:IsA("Beam") or item:IsA("Trail") then
			local effect = item :: any
			if effect.Enabled then
				effect.Enabled = false
				undo[item] = function()
					effect.Enabled = true
				end
			end
		elseif item:IsA("BillboardGui") or item:IsA("Light") then
			local shown = item :: any
			if shown.Enabled then
				shown.Enabled = false
				undo[item] = function()
					shown.Enabled = true
				end
			end
		elseif item:IsA("Humanoid") then
			-- O nome e a vida em cima da cabeça.
			local kind = item.DisplayDistanceType
			item.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
			undo[item] = function()
				item.DisplayDistanceType = kind
			end
		end
	end

	local function update()
		if os.clock() >= nextRefresh then
			nextRefresh = os.clock() + REFRESH_SECONDS
			for _, player in Players:GetPlayers() do
				local character = player.Character
				if character then
					for _, item in character:GetDescendants() do
						consider(item)
					end
				end
			end
		end
		for part in parts do
			part.LocalTransparencyModifier = 1
		end
	end

	local function restore()
		for part in parts do
			part.LocalTransparencyModifier = 0
		end
		for _, run in undo do
			run()
		end
		table.clear(parts)
		table.clear(undo)
	end

	update()
	return { Update = update, Restore = restore }
end

return HidePlayers
