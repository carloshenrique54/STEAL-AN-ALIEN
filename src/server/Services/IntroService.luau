--!strict
-- Menu e abertura (docs/HISTORIA.md). O menu e a cutscene são do cliente; aqui fica o que vale
-- de verdade: se o jogador já viu a abertura (atributo IntroSeen) e a proteção contra roubo
-- enquanto ele está no menu, que acaba sozinha mesmo que o cliente nunca avise.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config.Intro)
local Intro = require(ReplicatedStorage.Shared.Logic.Intro)
local Types = require(ReplicatedStorage.Shared.Types)
local NetServer = require(script.Parent.Parent.Net.NetServer)
local DataService = require(script.Parent.DataService)

local joinedAt: { [Player]: number } = {}
local closed: { [Player]: boolean } = {}

local IntroService = {}

-- Segundos que restam de proteção de quem ainda está no menu.
function IntroService:GetMenuProtection(player: Player): number
	local at = joinedAt[player]
	if not at then
		return 0
	end
	return Intro.Protection(at, os.clock(), closed[player] == true, Config.MenuProtectionSeconds)
end

local function onLoaded(player: Player, data: Types.PlayerData)
	joinedAt[player] = os.clock()
	player:SetAttribute("IntroSeen", data.IntroSeen)
end

local function onFinished(player: Player)
	local data = DataService:GetData(player)
	if not data then
		return
	end
	closed[player] = true
	data.IntroSeen = true
	player:SetAttribute("IntroSeen", true)
end

function IntroService:Init()
	DataService.ProfileLoaded:Connect(onLoaded)
end

function IntroService:Start()
	NetServer.On("IntroFinished", onFinished)
	Players.PlayerRemoving:Connect(function(player)
		joinedAt[player] = nil
		closed[player] = nil
	end)
end

return IntroService
