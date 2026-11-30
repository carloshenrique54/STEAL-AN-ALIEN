--!strict
-- Gosma: única moeda do jogo. Toda alteração passa por aqui.
-- O valor é replicado ao dono pelo atributo "Gosma" do Player (somente leitura no cliente).

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local DataService = require(script.Parent.DataService)
local Types = require(ReplicatedStorage.Shared.Types)

local CurrencyService = {}

local function isValidAmount(amount: number): boolean
	return type(amount) == "number" and amount == amount and amount >= 0 and amount < math.huge
end

local function sync(player: Player, data: Types.PlayerData)
	player:SetAttribute("Gosma", data.Gosma)
end

function CurrencyService:Get(player: Player): number
	local data = DataService:GetData(player)
	return if data then data.Gosma else 0
end

function CurrencyService:Add(player: Player, amount: number): boolean
	local data = DataService:GetData(player)
	if not data or not isValidAmount(amount) then
		return false
	end
	data.Gosma += amount
	sync(player, data)
	return true
end

-- Retorna false (sem alterar nada) se o saldo for insuficiente.
function CurrencyService:TrySpend(player: Player, amount: number): boolean
	local data = DataService:GetData(player)
	if not data or not isValidAmount(amount) or data.Gosma < amount then
		return false
	end
	data.Gosma -= amount
	sync(player, data)
	return true
end

function CurrencyService:Init()
	DataService.ProfileLoaded:Connect(sync)
end

return CurrencyService
