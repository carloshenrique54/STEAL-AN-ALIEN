--!strict
-- Ganhos offline (GDD seção 12): ao carregar o perfil, paga a fração da produção pelo tempo desde
-- o último salvamento (regra em Logic/Offline) e manda o resumo para a tela "Enquanto você estava
-- fora...". O horário é sempre o do servidor.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Economy = require(ReplicatedStorage.Shared.Config.Economy)
local Offline = require(ReplicatedStorage.Shared.Logic.Offline)
local Types = require(ReplicatedStorage.Shared.Types)
local AlienService = require(script.Parent.AlienService)
local CurrencyService = require(script.Parent.CurrencyService)
local DataService = require(script.Parent.DataService)
local NetServer = require(script.Parent.Parent.Net.NetServer)

local rules: Offline.Rules = {
	Fraction = Economy.OfflineEarningsFraction,
	CapSeconds = Economy.OfflineEarningsCapSeconds,
	ChamberCapSeconds = Economy.ChamberAccumulationCapSeconds,
	MinAwaySeconds = Economy.OfflineMinAwaySeconds,
}

local OfflineService = {}

local function settle(player: Player, data: Types.PlayerData)
	local now = os.time()
	local chambers: { [string]: Offline.Chamber } = {}
	local species: { string } = {}
	for slot, alienId in data.Chambers do
		local record = data.Aliens[alienId]
		if record then
			chambers[slot] = {
				Gps = AlienService:GetGosmaPerSecond(record),
				CollectedAt = data.ChamberCollectedAt[slot] or now,
			}
			table.insert(species, record.Species)
		end
	end

	local result = Offline.Settle(chambers, data.LastSeen, now, rules)
	if result.Away == 0 then
		return
	end
	-- Sem yield daqui até o pagamento: o tempo fora não pode ser pago duas vezes.
	data.LastSeen = now
	for slot, collectedAt in result.CollectedAt do
		data.ChamberCollectedAt[slot] = collectedAt
	end
	if result.Amount > 0 then
		CurrencyService:Add(player, result.Amount)
		NetServer.Send(player, "OfflineReport", result.Amount, result.Away, species)
	end
end

-- Debug: finge que o jogador saiu há `seconds` e está voltando agora.
function OfflineService:Simulate(player: Player, seconds: number)
	local data = DataService:GetData(player)
	if not data then
		return
	end
	local now = os.time()
	data.LastSeen = now - seconds
	for slot in data.Chambers do
		data.ChamberCollectedAt[slot] = (data.ChamberCollectedAt[slot] or now) - seconds
	end
	settle(player, data)
end

function OfflineService:Init()
	DataService.ProfileLoaded:Connect(settle)
end

return OfflineService
