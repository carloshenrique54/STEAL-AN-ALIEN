--!strict
-- Muros de zona do lado do cliente: nos portões, quem tem a credencial vê o vão liberado (verde
-- e quase invisível) e quem não tem vê a cortina vermelha da área restrita. Um muro derrubado por
-- um evento fica fantasma e deixa de colidir para todos. Quem invade é assunto do GuardService.

local Players = game:GetService("Players")
local Workspace = game:GetService("Workspace")

local Credentials = require(script.Parent.Parent.State.Credentials)
local IntroState = require(script.Parent.Parent.State.Intro)

local REFRESH_SECONDS = 1
local OPEN_TRANSPARENCY = 0.85
local ALLOWED = Color3.fromRGB(90, 230, 120)
local DENIED = Color3.fromRGB(255, 59, 78)
local ALLOWED_TRANSPARENCY = 0.93

local ZoneFenceController = {}

local function refreshFence(fence: Instance, gone: boolean)
	-- Open: derrubada por um evento, para todo mundo.
	local open = fence:GetAttribute("Open") == true
	local allowed = open or Credentials.CanEnter(fence.Name)
	for _, part in fence:GetChildren() do
		if not part:IsA("BasePart") then
			continue
		end
		local faded = open
		if part.Name == "Segment" then
			part.CanCollide = not open
		elseif part.Name == "GateBarrier" then
			part.Color = if allowed then ALLOWED else DENIED
			part.Transparency = if allowed then ALLOWED_TRANSPARENCY else 0.78
		elseif part.Name == "GateLamp" then
			part.Color = if allowed then ALLOWED else DENIED
			faded = false
		elseif part.Name == "GatePillar" or part.Name == "GateLintel" then
			faded = false
		end
		part.LocalTransparencyModifier = if gone then 1 elseif faded then OPEN_TRANSPARENCY else 0
		local warning = part:FindFirstChild("Warning")
		if warning and warning:IsA("SurfaceGui") then
			warning.Enabled = not gone and not open
		end
		local sign = part:FindFirstChild("Sign")
		if sign and sign:IsA("BillboardGui") then
			sign.Enabled = not allowed and not gone
		end
	end
end

local function refresh(folder: Instance)
	-- Na cutscene o mundo é o de antes das cercas.
	local gone = IntroState.IsPlaying()
	for _, fence in folder:GetChildren() do
		refreshFence(fence, gone)
	end
end

function ZoneFenceController:Start()
	local folder = Workspace:WaitForChild("ZoneFences")
	-- A compra libera o portão na hora; a repetição cobre peças que cheguem depois.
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
