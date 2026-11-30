--!strict
-- No Studio, mostra no Output as mudanças de Gosma replicadas pelo servidor.

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")

local DebugController = {}

function DebugController:Start()
	if not RunService:IsStudio() then
		return
	end
	local player = Players.LocalPlayer
	player:GetAttributeChangedSignal("Gosma"):Connect(function()
		print(`[Debug] Gosma no cliente: {player:GetAttribute("Gosma")}`)
	end)
	local current = player:GetAttribute("Gosma")
	if current ~= nil then
		print(`[Debug] Gosma no cliente: {current}`)
	end
end

return DebugController
