--!strict
-- O que o roubo muda para o jogador local: carregando um alien (ou atordoado) ele fica sem
-- ferramentas, e com um ladrão por perto o Bastão toma o lugar do Arpão. Quem carrega e quem
-- está atordoado vêm de atributos que o servidor replica; o modo Bastão é só da tela.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Steal = require(ReplicatedStorage.Shared.Logic.Steal)
local Signal = require(ReplicatedStorage.Shared.Util.Signal)

local player = Players.LocalPlayer
local changed = Signal.new() :: Signal.Signal<>
local batonMode = false
local alert = false

local TheftState = {}

-- Há uma faixa de roubo no alto da tela (carregando, sendo roubado ou um amigo sendo roubado).
-- No toque, o radar sai da frente enquanto isso.
function TheftState.IsAlert(): boolean
	return alert
end

function TheftState.SetAlert(value: boolean)
	alert = value
end

function TheftState.IsCarrying(): boolean
	return player:GetAttribute("CarryingFrom") ~= nil
end

function TheftState.IsStunned(): boolean
	return Steal.IsStunned(player:GetAttribute("StunnedUntil"), Workspace:GetServerTimeNow())
end

-- Há um ladrão ao alcance e o botão do Bastão está na tela (só no toque).
function TheftState.IsBatonMode(): boolean
	return batonMode
end

function TheftState.SetBatonMode(value: boolean)
	if batonMode ~= value then
		batonMode = value
		changed:Fire()
	end
end

-- Chama agora e quando o jogador começa ou para de carregar, ou o modo Bastão muda.
function TheftState.Observe(callback: (carrying: boolean, batonMode: boolean) -> ())
	local function notify()
		callback(TheftState.IsCarrying(), batonMode)
	end
	changed:Connect(notify)
	player:GetAttributeChangedSignal("CarryingFrom"):Connect(notify)
	notify()
end

return TheftState
