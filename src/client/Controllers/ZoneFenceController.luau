--!strict
-- Cercas de zona, só no visual: as liberadas para o jogador local ficam quase transparentes
-- e sem placa. Quem barra a passagem é o servidor (ZoneService).

local Workspace = game:GetService("Workspace")

local Credentials = require(script.Parent.Parent.State.Credentials)

local REFRESH_SECONDS = 1
local OPEN_TRANSPARENCY = 0.85

local ZoneFenceController = {}

local function refresh(folder: Instance)
	for _, fence in folder:GetChildren() do
		local open = Credentials.CanEnter(fence.Name)
		for _, part in fence:GetChildren() do
			if part:IsA("BasePart") then
				part.LocalTransparencyModifier = if open then OPEN_TRANSPARENCY else 0
				local sign = part:FindFirstChild("Sign")
				if sign and sign:IsA("BillboardGui") then
					sign.Enabled = not open
				end
			end
		end
	end
end

function ZoneFenceController:Start()
	local folder = Workspace:WaitForChild("ZoneFences")
	-- Repetido porque, com StreamingEnabled, os pedaços da cerca chegam aos poucos.
	while true do
		refresh(folder)
		task.wait(REFRESH_SECONDS)
	end
end

return ZoneFenceController
