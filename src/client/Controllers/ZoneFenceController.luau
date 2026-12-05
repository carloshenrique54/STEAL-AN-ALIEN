--!strict
-- Paredes de zona do lado do cliente: para o jogador local, as liberadas deixam de colidir,
-- ficam quase invisíveis e perdem a placa. O servidor (ZoneService) cuida de quem trapacear.

local Players = game:GetService("Players")
local Workspace = game:GetService("Workspace")

local Credentials = require(script.Parent.Parent.State.Credentials)
local IntroState = require(script.Parent.Parent.State.Intro)

local REFRESH_SECONDS = 1
local OPEN_TRANSPARENCY = 0.85

local ZoneFenceController = {}

local function refresh(folder: Instance)
	-- Na cutscene o mundo é o de antes das cercas.
	local gone = IntroState.IsPlaying()
	for _, fence in folder:GetChildren() do
		-- Open: derrubada por um evento, para todo mundo.
		local open = Credentials.CanEnter(fence.Name) or fence:GetAttribute("Open") == true
		for _, part in fence:GetChildren() do
			if part:IsA("BasePart") then
				-- Só os painéis barram; os filetes são enfeite.
				if part.Name == "Segment" then
					part.CanCollide = not open
				end
				part.LocalTransparencyModifier = if gone then 1 elseif open then OPEN_TRANSPARENCY else 0
				local sign = part:FindFirstChild("Sign")
				if sign and sign:IsA("BillboardGui") then
					sign.Enabled = not open and not gone
				end
			end
		end
	end
end

function ZoneFenceController:Start()
	local folder = Workspace:WaitForChild("ZoneFences")
	-- A compra abre a parede na hora; a repetição cobre pedaços que cheguem depois.
	Players.LocalPlayer.AttributeChanged:Connect(function(name)
		if string.sub(name, 1, 11) == "Credential_" then
			refresh(folder)
		end
	end)
	IntroState.ObservePlaying(function()
		refresh(folder)
	end)
	while true do
		refresh(folder)
		task.wait(REFRESH_SECONDS)
	end
end

return ZoneFenceController
