--!strict
-- Mostra a cartinha depois da primeira captura de uma espécie, quando a cena de captura acaba.
-- Fecha no botão ou tocando fora. Com "Cenas animadas" desligado, aparece sem animação.

local Players = game:GetService("Players")

local NetClient = require(script.Parent.Parent.Net.NetClient)
local Accessibility = require(script.Parent.Parent.State.Accessibility)
local SettingsState = require(script.Parent.Parent.State.Settings)
local AlienCard = require(script.Parent.Parent.UI.AlienCard)
local CardReveal = require(script.Parent.Parent.UI.CardReveal)
local Modal = require(script.Parent.Parent.UI.Modal)

-- Depois da cena de captura (CaptureSceneController).
local AFTER_SCENE = 1.8
local WITHOUT_SCENE = 0.4

local player = Players.LocalPlayer

local AlienCardController = {}

local function show(speciesId: string, animate: boolean)
	local modal = Modal.new("AlienCardWindow", player:WaitForChild("PlayerGui"))
	-- Acabou de ser capturado: no mínimo o estado normal conta como descoberto.
	local caught = player:GetAttribute(`Catalog_{speciesId}`)
	local mask = if type(caught) == "number" and caught > 0 then caught else 1
	local card = AlienCard.new(modal.Gui, speciesId, mask)
	card.Panel.Close.Activated:Connect(modal.Close)
	modal.Open()
	if not modal.Gui.Enabled then
		modal.Gui:Destroy()
		return
	end
	modal.Gui:GetPropertyChangedSignal("Enabled"):Connect(function()
		if not modal.Gui.Enabled then
			modal.Gui:Destroy()
		end
	end)
	if animate and not Accessibility.ReducedMotion() then
		CardReveal.Play(modal.Gui, card, speciesId)
	end
end

function AlienCardController:Start()
	local pending: string? = nil

	NetClient.On("PullStarted", function(alien: any)
		pending = nil
		if typeof(alien) ~= "Instance" then
			return
		end
		local speciesId = alien:GetAttribute("Species")
		if type(speciesId) ~= "string" or not AlienCard.Has(speciesId) then
			return
		end
		local caught = player:GetAttribute(`Catalog_{speciesId}`)
		if type(caught) ~= "number" or caught == 0 then
			pending = speciesId
		end
	end)

	NetClient.On("PullEnded", function(result: any)
		local speciesId = pending
		pending = nil
		if result ~= "Captured" or not speciesId then
			return
		end
		local animate = SettingsState.Animations()
		task.delay(if animate then AFTER_SCENE else WITHOUT_SCENE, show, speciesId, animate)
	end)
end

return AlienCardController
