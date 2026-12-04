--!strict
-- Tela da Câmara de Mutação: a lista de aliens com o preço, o texto grande do resultado e a
-- faixa das mutações raríssimas. Quem decide preço e sorteio é o servidor.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Config = require(ReplicatedStorage.Shared.Config.MutationChamber)
local Mutations = require(ReplicatedStorage.Shared.Config.Mutations)
local Rarities = require(ReplicatedStorage.Shared.Config.Rarities)
local Species = require(ReplicatedStorage.Shared.Config.Species)
local Tutorial = require(ReplicatedStorage.Shared.Config.Tutorial)
local Format = require(ReplicatedStorage.Shared.Util.Format)
local NetClient = require(script.Parent.Parent.Net.NetClient)
local Widgets = require(script.Parent.Parent.UI.Widgets)

local Colors = Widgets.Colors
local ROW_HEIGHT = 86
local REVEAL_SECONDS = 3
local BANNER_SECONDS = 4
local FLASH_SECONDS = 0.7

local MutationController = {}

local function times(multiplier: number): string
	return "×" .. (string.gsub(tostring(multiplier), "%.", ","))
end

local function row(parent: Instance, order: number, alien: any, gosma: number)
	local species = Species.ById[alien.Species]
	local rarity = Rarities.ById[species.Rarity]
	local rarityColor = Color3.fromHex(rarity.Color)
	local mutation = if alien.Mutation then Mutations.ById[alien.Mutation] else nil
	local card = Widgets.Card(parent, `Alien{alien.Id}`, order, ROW_HEIGHT, rarityColor)

	local title = Widgets.FitLabel(card, `{species.DisplayName} · {rarity.DisplayName}`, 15, rarityColor)
	title.Position = UDim2.fromOffset(22, 8)
	title.Size = UDim2.new(1, -134, 0, 20)
	local rate = Widgets.Label(card, `{Format.Number(alien.GosmaPerSecond)} Gosma/s`, 13, Color3.new(1, 1, 1))
	rate.Position = UDim2.fromOffset(22, 30)
	rate.Size = UDim2.new(1, -134, 0, 18)

	local affordable = gosma >= alien.Cost
	local mutate = Widgets.Button(
		card,
		"Mutate",
		`{if affordable then "MUTAR" else "FALTA GOSMA"}\n{if alien.Free
			then "GRÁTIS"
			else Format.Number(alien.Cost)}`,
		if affordable then Colors.Green else Colors.Disabled
	)
	mutate.AnchorPoint = Vector2.new(1, 0)
	mutate.Position = UDim2.new(1, -8, 0, 8)
	mutate.Size = UDim2.fromOffset(100, 46)
	if affordable then
		Widgets.Confirmed(mutate, function()
			NetClient.Send("MutationStart", alien.Id)
		end)
	end

	local detail = if alien.Free
		then `Mutação grátis de novato: sai {Mutations.ById[Tutorial.FreeMutation].DisplayName}.`
		elseif
			mutation
		then `Já é {mutation.DisplayName} ({times(mutation.Multiplier)}). A nova substitui esta.`
		else "Sem mutação: qualquer resultado aumenta a produção."
	local note = Widgets.FitLabel(card, detail, 12, if mutation then Colors.Orange else Colors.Muted)
	note.Position = UDim2.fromOffset(22, 60)
	note.Size = UDim2.new(1, -30, 0, 18)
end

local function bigText(parent: Instance, content: string, color: Color3, y: number, height: number): TextLabel
	local text = Widgets.Label(parent, content, height, color)
	text.TextXAlignment = Enum.TextXAlignment.Center
	text.TextScaled = true
	text.AnchorPoint = Vector2.new(0.5, 0.5)
	text.Position = UDim2.fromScale(0.5, y)
	text.Size = UDim2.new(0.8, 0, 0, height)
	text.TextStrokeTransparency = 0
	return text
end

function MutationController:Start()
	local player = Players.LocalPlayer
	local panel = Widgets.ListPanel({
		Name = "MutationHud",
		Title = "Câmara de Mutação",
		TitleColor = Colors.Green,
		Subtitle = `A mutação é sorteada e leva {Config.DurationSeconds} s, sem produzir.`,
		Footer = "Mutar de novo troca a mutação atual, até por uma pior.",
		CloseDistance = Config.UseDistance / 2,
	})

	local effects = Instance.new("ScreenGui")
	effects.Name = "MutationEffects"
	effects.ResetOnSpawn = false
	effects.IgnoreGuiInset = true
	effects.DisplayOrder = 8
	effects.Parent = player:WaitForChild("PlayerGui")

	local function holder(name: string, seconds: number): Frame
		local old = effects:FindFirstChild(name)
		if old then
			old:Destroy()
		end
		local new = Instance.new("Frame")
		new.Name = name
		new.BackgroundTransparency = 1
		new.Size = UDim2.fromScale(1, 1)
		new.Parent = effects
		task.delay(seconds, function()
			new:Destroy()
		end)
		return new
	end

	NetClient.On("MutationOffers", function(list: any)
		if type(list) ~= "table" or #list == 0 then
			panel.Close()
			return
		end
		local rows = panel.Open()
		local gosma = player:GetAttribute("Gosma")
		for index, alien in list do
			row(rows, index, alien, if type(gosma) == "number" then gosma else 0)
		end
	end)

	NetClient.On("MutationRevealed", function(speciesId: string, mutationId: string)
		local species, mutation = Species.ById[speciesId], Mutations.ById[mutationId]
		if not species or not mutation then
			return
		end
		local frame = holder("Reveal", REVEAL_SECONDS)
		local color = Color3.fromHex(mutation.Color)
		local name = bigText(frame, `{Format.Upper(mutation.DisplayName)}!`, color, 0.3, 56)
		bigText(
			frame,
			`{species.DisplayName} agora produz {times(mutation.Multiplier)}`,
			Color3.new(1, 1, 1),
			0.42,
			24
		)
		local scale = Instance.new("UIScale")
		scale.Scale = 0.3
		scale.Parent = name
		TweenService:Create(scale, TweenInfo.new(0.35, Enum.EasingStyle.Back), { Scale = 1 }):Play()
	end)

	NetClient.On("MutationAnnounce", function(content: string, mutationId: string, position: Vector3)
		local mutation = Mutations.ById[mutationId]
		if not mutation then
			return
		end
		local frame = holder("Banner", BANNER_SECONDS)
		local band = Instance.new("Frame")
		band.BackgroundColor3 = Colors.Panel
		band.BackgroundTransparency = 0.15
		band.BorderSizePixel = 0
		band.AnchorPoint = Vector2.new(0, 0.5)
		band.Position = UDim2.fromScale(0, 0.18)
		band.Size = UDim2.new(1, 0, 0, 64)
		band.Parent = frame
		bigText(band, content, Color3.fromHex(mutation.Color), 0.5, 34)

		local character = player.Character
		local root = character and character:FindFirstChild("HumanoidRootPart")
		if root and root:IsA("BasePart") and (root.Position - position).Magnitude <= Config.FlashRadius then
			local flash = Instance.new("Frame")
			flash.BackgroundColor3 = Color3.new(1, 1, 1)
			flash.BackgroundTransparency = 0.25
			flash.BorderSizePixel = 0
			flash.Size = UDim2.fromScale(1, 1)
			flash.Parent = frame
			TweenService:Create(flash, TweenInfo.new(FLASH_SECONDS), { BackgroundTransparency = 1 }):Play()
		end
	end)
end

return MutationController
