--!strict
-- Janela dos mercadores: o que cada um compra ou vende. As ofertas e os preços vêm do servidor
-- (MerchantOpen), que também confere tudo no negócio. O desenho fica em client/UI/MerchantWindow.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config.Merchants)
local NetClient = require(script.Parent.Parent.Net.NetClient)
local MerchantWindow = require(script.Parent.Parent.UI.MerchantWindow)

local MerchantController = {}

function MerchantController:Start()
	local playerGui = Players.LocalPlayer:WaitForChild("PlayerGui")
	local windows: { [string]: MerchantWindow.MerchantWindow } = {}

	NetClient.On("MerchantOpen", function(merchantId: any, offers: any)
		local merchant = if type(merchantId) == "string" then Config.ById[merchantId] else nil
		if not merchant or type(offers) ~= "table" then
			return
		end
		local window = windows[merchant.Id]
		if not window then
			window = MerchantWindow.new(playerGui, merchant)
			windows[merchant.Id] = window
		end
		window.Show(offers)
	end)
end

return MerchantController
