--!strict
-- Laboratório: tela de melhorias do equipamento de caça (botão LAB / tecla L). Mostra o
-- nível, o efeito atual e o próximo, e o custo. Quem melhora é o servidor.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")

local Backpack = require(ReplicatedStorage.Shared.Config.Backpack)
local Detector = require(ReplicatedStorage.Shared.Config.Detector)
local Harpoon = require(ReplicatedStorage.Shared.Config.Harpoon)
local BaseLevels = require(ReplicatedStorage.Shared.Config.BaseLevels)
local Security = require(ReplicatedStorage.Shared.Config.Security)
local Upgrades = require(ReplicatedStorage.Shared.Config.Upgrades)
local Rarities = require(ReplicatedStorage.Shared.Config.Rarities)
local Zones = require(ReplicatedStorage.Shared.Config.Zones)
local BaseProgress = require(ReplicatedStorage.Shared.Logic.BaseProgress)
local UpgradeLogic = require(ReplicatedStorage.Shared.Logic.Upgrades)
local Format = require(ReplicatedStorage.Shared.Util.Format)
local SettingsController = require(script.Parent.SettingsController)
local WardrobeController = require(script.Parent.WardrobeController)
local NetClient = require(script.Parent.Parent.Net.NetClient)
local Icons = require(script.Parent.Parent.UI.Icons)
local Kit = require(script.Parent.Parent.UI.Kit)
local MenuBar = require(script.Parent.Parent.UI.MenuBar)
local Modal = require(script.Parent.Parent.UI.Modal)
local Theme = require(script.Parent.Parent.UI.Theme)
local Window = require(script.Parent.Parent.UI.Window)

local Colors = Theme.Colors
local ACTION_WIDTH = 132
local RESERVED = ACTION_WIDTH + 24
-- As credenciais de zona vêm depois da base e dos equipamentos na lista.
local CREDENTIAL_ORDER = 100

local player = Players.LocalPlayer

local LabController = {}

-- O que um equipamento faz num nível: nome do efeito, valor e unidade.
local function effect(kindId: string, level: number): (string, string, string)
	local function at(values: { number }): string
		return (string.gsub(tostring(values[math.min(level, #values)]), "%.", ","))
	end
	if kindId == "Harpoon" then
		return "Força do puxão", `×{at(Harpoon.PowerByLevel)}`, ""
	elseif kindId == "Detector" then
		return "Alcance", at(Detector.RangeByLevel), " studs"
	elseif kindId == "DoorLock" then
		return "Trava", at(Security.Door.LockSecondsByLevel), " s"
	elseif kindId == "SealedChamber" then
		return "Selos", at(Security.Seal.SlotsByLevel), ""
	end
	return "Capacidade", at(Backpack.CapacityByLevel), " aliens"
end

-- Um cartão com o botão de compra à direita.
local function offer(list: Instance, name: string, order: number, tag: Color3, title: string)
	local card = Window.Card(list, name, order, Window.RowHeight, tag)
	local heading, detail = Window.Lines(card, title, "", RESERVED)
	local buy = Window.Action(card, "Buy", "", Colors.Warning)
	Window.AtRight(buy, 8, ACTION_WIDTH)
	return heading, detail, buy
end

-- Pinta o botão de uma melhoria: preço, quanto falta ou "no máximo".
local function paintUpgrade(buy: Window.Action, cost: number?)
	if not cost then
		buy.Paint("NO MÁXIMO", Colors.Warning, false)
		return
	end
	local enabled, text = Window.Price("MELHORAR", cost, Window.Number(player, "Gosma", 0))
	buy.Paint(text, Colors.Warning, enabled)
end

local function baseRow(list: Instance)
	local heading, detail, buy = offer(list, "Base", 0, Colors.Accent, "")
	Window.Watch(player, { "BaseLevel", "Gosma" }, function()
		local level = math.clamp(Window.Number(player, "BaseLevel", 1), 1, BaseLevels.Max)
		local current = BaseLevels.List[level]
		local nextOne = BaseProgress.Next(BaseLevels.List, level)
		heading.Text = current.Name
		detail.Text = if nextOne
			then `Sua base · {current.Chambers} → {nextOne.Chambers} câmaras`
			else `Sua base · {current.Chambers} câmaras`
		paintUpgrade(buy, if nextOne then nextOne.Cost else nil)
	end)
	buy.Root.Activated:Connect(function()
		NetClient.Send("BaseUpgrade")
	end)
end

local function upgradeRow(list: Instance, kind: Upgrades.Kind)
	local _, detail, buy = offer(list, kind.Id, kind.Order, Colors.Accent, kind.DisplayName)
	local attribute = `Upgrade_{kind.Id}`
	Window.Watch(player, { attribute, "Gosma" }, function()
		local level = Window.Number(player, attribute, 1)
		local top = UpgradeLogic.MaxLevel(kind.Costs)
		local name, value, unit = effect(kind.Id, level)
		if level < top then
			local _, upcoming = effect(kind.Id, level + 1)
			value ..= ` → {upcoming}`
		end
		detail.Text = `Nv {level}/{top} · {name} {value}{unit}`
		paintUpgrade(buy, UpgradeLogic.NextCost(kind.Costs, level))
	end)
	buy.Root.Activated:Connect(function()
		NetClient.Send("UpgradeBuy", kind.Id)
	end)
end

local function credentialRow(list: Instance, zone: Zones.Zone, order: number)
	local tag = Color3.fromHex(zone.FenceColor or "#FFFFFF")
	local _, detail, buy =
		offer(list, `Credential{zone.Id}`, order, tag, zone.CredentialName or zone.DisplayName)
	detail.Text = `{zone.DisplayName} · até {Rarities.ById[zone.MaxRarity].DisplayName}`

	local required = if zone.Requires then Zones.ById[zone.Requires] else nil
	local cost = zone.CredentialCost :: number
	local attributes = { `Credential_{zone.Id}`, "Gosma" }
	if required then
		table.insert(attributes, `Credential_{required.Id}`)
	end
	Window.Watch(player, attributes, function()
		if player:GetAttribute(`Credential_{zone.Id}`) == true then
			buy.Paint("LIBERADA", Colors.Positive, true)
		elseif required and player:GetAttribute(`Credential_{required.Id}`) ~= true then
			-- "Credencial Azul" vira "AZUL": o nome inteiro não cabe no botão.
			local short = string.gsub(required.CredentialName or required.DisplayName, "^Credencial ", "")
			buy.Paint(`REQUER A\n{Format.Upper(short)}`, Colors.Warning, false)
		else
			local enabled, text = Window.Price("LIBERAR", cost, Window.Number(player, "Gosma", 0))
			buy.Paint(text, Colors.Warning, enabled)
		end
	end)
	buy.Root.Activated:Connect(function()
		NetClient.Send("CredentialBuy", zone.Id)
	end)
end

function LabController:Start()
	local modal = Modal.new("LabWindow", player:WaitForChild("PlayerGui"))
	-- Em telas baixas (celular) a janela ocupa a altura toda e a lista rola.
	local panel =
		Window.new(modal.Gui, "LabPanel", "Laboratório", UDim2.new(0, 460, 1, -8), Vector2.new(460, 450))
	panel.Close.Activated:Connect(modal.Close)

	local list = Window.List(panel.Root, Window.ContentTop, 6)
	baseRow(list)
	for _, kind in Upgrades.List do
		upgradeRow(list, kind)
	end
	for index, zone in Zones.List do
		if zone.CredentialCost then
			credentialRow(list, zone, CREDENTIAL_ORDER + index)
		end
	end

	-- A engrenagem das Configurações fica no topo, ao lado do fechar (no teclado, tecla P).
	local gear = Kit.Button(panel.Root, "Settings", Colors.SurfaceRaised, Theme.Radius.Small)
	gear.Root.AnchorPoint = Vector2.new(1, 0)
	gear.Root.Position = UDim2.new(1, -(Modal.CloseSize + 16), 0, panel.Title.Position.Y.Offset)
	gear.Root.Size = UDim2.fromOffset(Modal.CloseSize, Modal.CloseSize)
	panel.Title.Size = UDim2.new(1, -(Modal.CloseSize * 3 + 48), 0, Modal.CloseSize)
	local icon = Icons.new(gear.Face, "Gear", UDim2.fromOffset(28, 28))
	icon.AnchorPoint = Vector2.new(0.5, 0.5)
	icon.Position = UDim2.fromScale(0.5, 0.5)
	gear.Root.Activated:Connect(function()
		modal.Close()
		SettingsController.Open()
	end)

	-- Ao lado, a aparência (ferramenta, mochila e cores).
	local shirt = Kit.Button(panel.Root, "Wardrobe", Colors.SurfaceRaised, Theme.Radius.Small)
	shirt.Root.AnchorPoint = Vector2.new(1, 0)
	shirt.Root.Position = UDim2.new(1, -(Modal.CloseSize * 2 + 24), 0, panel.Title.Position.Y.Offset)
	shirt.Root.Size = UDim2.fromOffset(Modal.CloseSize, Modal.CloseSize)
	local drawing = Icons.new(shirt.Face, "Shirt", UDim2.fromOffset(28, 28))
	drawing.AnchorPoint = Vector2.new(0.5, 0.5)
	drawing.Position = UDim2.fromScale(0.5, 0.5)
	shirt.Root.Activated:Connect(function()
		modal.Close()
		WardrobeController.Open()
	end)

	MenuBar.Add({
		Name = "LabButton",
		Id = "Lab",
		Order = 1,
		Label = "LAB",
		Color = Colors.Accent,
		Icon = "Flask",
		Activated = modal.Toggle,
	})
	UserInputService.InputBegan:Connect(function(input, processed)
		if not processed and input.KeyCode == Enum.KeyCode.L then
			modal.Toggle()
		end
	end)
end

return LabController
