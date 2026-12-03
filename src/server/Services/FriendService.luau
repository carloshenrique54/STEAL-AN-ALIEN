--!strict
-- Quem é amigo de quem neste servidor. A consulta ao Roblox demora, então é feita quando o
-- jogador entra e guardada; os outros serviços só leem o cache.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Signal = require(ReplicatedStorage.Shared.Util.Signal)

local pairsOf: { [Player]: { [Player]: boolean } } = {}

local FriendService = {
	-- Disparado quando alguma amizade conhecida muda.
	Changed = Signal.new() :: Signal.Signal<>,
}

function FriendService:AreFriends(a: Player, b: Player): boolean
	local set = pairsOf[a]
	return set ~= nil and set[b] == true
end

function FriendService:GetFriends(player: Player): { Player }
	local list: { Player } = {}
	local set = pairsOf[player]
	if set then
		for other in set do
			table.insert(list, other)
		end
	end
	return list
end

-- Também usado pelo debug: o teste local não tem contas amigas de verdade.
function FriendService:SetFriends(a: Player, b: Player, friends: boolean)
	if a == b or a.Parent ~= Players or b.Parent ~= Players then
		return
	end
	local setA: { [Player]: boolean } = pairsOf[a] or {}
	local setB: { [Player]: boolean } = pairsOf[b] or {}
	pairsOf[a] = setA
	pairsOf[b] = setB
	if friends then
		setA[b] = true
		setB[a] = true
	else
		setA[b] = nil
		setB[a] = nil
	end
	FriendService.Changed:Fire()
end

local function lookUp(player: Player)
	for _, other in Players:GetPlayers() do
		if other ~= player then
			task.spawn(function()
				local ok, friends = pcall(function()
					return player:IsFriendsWithAsync(other.UserId)
				end)
				if ok and friends then
					FriendService:SetFriends(player, other, true)
				end
			end)
		end
	end
end

function FriendService:Start()
	Players.PlayerAdded:Connect(lookUp)
	Players.PlayerRemoving:Connect(function(player)
		pairsOf[player] = nil
		for _, set in pairsOf do
			set[player] = nil
		end
		FriendService.Changed:Fire()
	end)
	for _, player in Players:GetPlayers() do
		lookUp(player)
	end
end

return FriendService
