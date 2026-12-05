--!strict
-- Iscas: botão ISCA (tecla G) joga a isca escolhida na direção da câmera; a troca (tecla T)
-- alterna Comum/Radioativa/Cósmica. No teclado, os botões dão lugar a um quadro com a isca
-- escolhida. O servidor escolhe o esconderijo, cobra e sorteia.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local Baits = require(ReplicatedStorage.Shared.Config.Baits)
local Gadgets = require(ReplicatedStorage.Shared.Config.Gadgets)
local BaitShop = require(ReplicatedStorage.Shared.Logic.BaitShop)
local Format = require(ReplicatedStorage.Shared.Util.Format)
local NetClient = require(script.Parent.Parent.Net.NetClient)
local InputMode = require(script.Parent.Parent.State.InputMode)
local PullState = require(script.Parent.Parent.State.PullState)
local TheftState = require(script.Parent.Parent.State.TheftState)
local TouchSlots = require(script.Parent.Parent.State.TouchSlots)
local Icons = require(script.Parent.Parent.UI.Icons)
local Kit = require(script.Parent.Parent.UI.Kit)
local MenuBar = require(script.Parent.Parent.UI.MenuBar)
local Modal = require(script.Parent.Parent.UI.Modal)
local Theme = require(script.Parent.Parent.UI.Theme)

local BaitController = {}

function BaitController:Start()
	local Fusion =
		require(ReplicatedStorage:WaitForChild("Packages"):WaitForChild("Fusion") :: ModuleScript) :: any
	local scope = Fusion.scoped(Fusion)
	local Children, OnEvent = Fusion.Children, Fusion.OnEvent

	local player = Players.LocalPlayer
	local selected = scope:Value(1)
	-- Segundos até a isca grátis voltar (0 = pronta); atualizado ~4x/s.
	local freeIn = scope:Value(0)
	local touchButtons = scope:Value(false)
	InputMode.Observe(function(value)
		touchButtons:set(value)
	end)
	-- Durante o puxão os botões da isca saem da frente dos comandos do minigame.
	local pulling = scope:Value(false)
	PullState.Observe(function(value)
		pulling:set(value)
	end)
	local carrying = scope:Value(false)
	TheftState.Observe(function(value)
		carrying:set(value)
	end)
	local function showsButtons(use: any): boolean
		return use(touchButtons) and not use(pulling) and not use(carrying)
	end
	local slots = scope:Value(nil :: any)
	TouchSlots.Observe(function(layout)
		slots:set(layout)
	end)

	local function slotPosition(name: string)
		return scope:Computed(function(use: any)
			return TouchSlots.Position(use(slots)[name])
		end)
	end
	local function slotSize(name: string)
		return scope:Computed(function(use: any)
			return TouchSlots.Size(use(slots)[name])
		end)
	end

	local function current()
		return Baits.List[Fusion.peek(selected)]
	end

	local function throw()
		local camera = Workspace.CurrentCamera
		if camera and not TheftState.IsCarrying() and not TheftState.IsStunned() then
			NetClient.Send("BaitThrow", current().Id, camera.CFrame.LookVector)
		end
	end

	local function cycle()
		selected:set(Fusion.peek(selected) % #Baits.List + 1)
	end

	-- Estoque por isca, replicado pelo servidor nos atributos BaitStock_<Id>.
	local stock = scope:Value({} :: { [string]: number })
	local shop = Modal.new("ShopHud", player:WaitForChild("PlayerGui"))
	local function syncStock()
		local counts: { [string]: number } = {}
		for _, bait in Baits.List do
			counts[bait.Id] = player:GetAttribute(`BaitStock_{bait.Id}`) or 0
		end
		stock:set(counts)
	end
	for _, bait in Baits.List do
		player:GetAttributeChangedSignal(`BaitStock_{bait.Id}`):Connect(syncStock)
	end
	syncStock()

	-- Linha de um aparelho (compra única), abaixo das iscas.
	local function gadgetRow(gadget: Gadgets.Gadget, order: number)
		local owned = scope:Value(false)
		local function sync()
			owned:set(player:GetAttribute(`Gadget_{gadget.Id}`) == true)
		end
		player:GetAttributeChangedSignal(`Gadget_{gadget.Id}`):Connect(sync)
		sync()
		return scope:New("Frame")({
			Name = gadget.Id,
			Size = UDim2.new(1, 0, 0, 48),
			BackgroundTransparency = 1,
			LayoutOrder = order,
			[Children] = {
				scope:New("TextLabel")({
					Size = UDim2.fromScale(0.6, 1),
					BackgroundTransparency = 1,
					Font = Enum.Font.FredokaOne,
					TextSize = 15,
					TextXAlignment = Enum.TextXAlignment.Left,
					TextColor3 = Color3.new(1, 1, 1),
					Text = `{gadget.DisplayName} ({Format.Number(gadget.Price)})\n{gadget.Description}`,
				}),
				scope:New("TextButton")({
					Name = "Buy",
					AnchorPoint = Vector2.new(1, 0.5),
					Position = UDim2.fromScale(1, 0.5),
					Size = UDim2.fromOffset(110, 44),
					BackgroundColor3 = scope:Computed(function(use)
						return if use(owned)
							then Color3.fromRGB(120, 126, 140)
							else Color3.fromRGB(190, 255, 120)
					end),
					Font = Enum.Font.FredokaOne,
					TextSize = 15,
					TextColor3 = Color3.fromRGB(20, 24, 36),
					Text = scope:Computed(function(use)
						return if use(owned) then "COMPRADO" else "COMPRAR"
					end),
					[OnEvent("Activated")] = function()
						if not Fusion.peek(owned) then
							NetClient.Send("GadgetBuy", gadget.Id)
						end
					end,
					[Children] = { scope:New("UICorner")({ CornerRadius = UDim.new(0, 8) }) } :: any,
				}),
			} :: any,
		})
	end

	local function buyButton(bait: Baits.Bait, quantity: number)
		return scope:New("TextButton")({
			Name = `Buy{quantity}`,
			Size = UDim2.fromOffset(64, 44),
			BackgroundColor3 = Color3.fromRGB(0, 229, 255),
			Font = Enum.Font.FredokaOne,
			TextSize = 14,
			TextColor3 = Color3.fromRGB(20, 24, 36),
			Text = `+{quantity}`,
			[OnEvent("Activated")] = function()
				NetClient.Send("BaitBuy", bait.Id, quantity)
			end,
			[Children] = { scope:New("UICorner")({ CornerRadius = UDim.new(0, 8) }) } :: any,
		})
	end

	local function shopRow(bait: Baits.Bait)
		local buttons: { any } = {
			scope:New("UIListLayout")({
				FillDirection = Enum.FillDirection.Horizontal,
				HorizontalAlignment = Enum.HorizontalAlignment.Right,
				VerticalAlignment = Enum.VerticalAlignment.Center,
				Padding = UDim.new(0, 6),
			}),
		}
		for _, quantity in Baits.BuyQuantities do
			table.insert(buttons, buyButton(bait, quantity))
		end
		return scope:New("Frame")({
			Name = bait.Id,
			Size = UDim2.new(1, 0, 0, 48),
			BackgroundTransparency = 1,
			LayoutOrder = bait.Order,
			[Children] = {
				scope:New("TextLabel")({
					Size = UDim2.fromScale(0.55, 1),
					BackgroundTransparency = 1,
					Font = Enum.Font.FredokaOne,
					TextSize = 15,
					TextXAlignment = Enum.TextXAlignment.Left,
					TextColor3 = Color3.fromHex(bait.Color),
					Text = scope:Computed(function(use)
						return `{bait.DisplayName} ({Format.Number(bait.Price)})\nTem: {use(stock)[bait.Id] or 0}`
					end),
				}),
				scope:New("Frame")({
					AnchorPoint = Vector2.new(1, 0),
					Position = UDim2.fromScale(1, 0),
					Size = UDim2.fromScale(0.45, 1),
					BackgroundTransparency = 1,
					[Children] = buttons :: any,
				}),
			} :: any,
		})
	end

	local rows: { any } = {
		scope:New("UIListLayout")({ SortOrder = Enum.SortOrder.LayoutOrder, Padding = UDim.new(0, 4) }),
		scope:New("UIPadding")({
			PaddingTop = UDim.new(0, 56),
			PaddingLeft = UDim.new(0, 10),
			PaddingRight = UDim.new(0, 10),
		}),
	}
	for _, bait in Baits.List do
		table.insert(rows, shopRow(bait))
	end
	for index, gadget in Gadgets.List do
		table.insert(rows, gadgetRow(gadget, #Baits.List + index))
	end
	local shopHeight = 60 + (#Baits.List + #Gadgets.List) * 52

	local gui = scope:New("ScreenGui")({
		Name = "BaitHud",
		ResetOnSpawn = false,
		ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
		Parent = player:WaitForChild("PlayerGui"),
	})

	local function baitColor(use: any): Color3
		return Color3.fromHex(Baits.List[use(selected)].Color)
	end

	-- Botão redondo no lugar `slot` do toque.
	local function huntButton(name: string, slot: string, color: any, action: () -> ())
		local button = Kit.Button(gui, name, Theme.Colors.Surface, Theme.Radius.Round)
		scope:Hydrate(button.Root)({
			AnchorPoint = Vector2.new(1, 1),
			Position = slotPosition(slot),
			Size = slotSize(slot),
			Visible = scope:Computed(showsButtons),
			[OnEvent("Activated")] = action,
		})
		scope:Hydrate(button.Face)({ BackgroundColor3 = color })
		return button
	end

	-- A ISCA tem a cor da isca escolhida, o nome dela embaixo e a quantidade num selo.
	local bait = huntButton("BaitButton", "Bait", scope:Computed(baitColor), throw)
	local title = Kit.Label(bait.Face, "Title", "ISCA", Theme.TextSize.Title, Theme.Colors.Light)
	title.Position = UDim2.fromScale(0, 0.28)
	title.Size = UDim2.fromScale(1, 0.36)
	Kit.Inked(title)
	local kind = Kit.Label(bait.Face, "Kind", "", Theme.TextSize.Tiny, Theme.Colors.Light)
	kind.Position = UDim2.fromScale(0, 0.62)
	kind.Size = UDim2.fromScale(1, 0.24)
	Kit.Inked(kind)
	scope:Hydrate(kind)({
		Text = scope:Computed(function(use)
			return Baits.List[use(selected)].DisplayName
		end),
	})

	local function badge(use: any): BaitShop.Badge
		local chosen = Baits.List[use(selected)]
		return BaitShop.Badge(use(stock)[chosen.Id] or 0, chosen.FreeEverySeconds ~= nil, use(freeIn))
	end
	local tones = {
		Free = Theme.Colors.Positive,
		Stock = Theme.Colors.Surface,
		Waiting = Theme.Colors.SurfaceRaised,
		Empty = Theme.Colors.Danger,
	}
	local seal = Kit.Panel(bait.Root, "Badge", Theme.Colors.Surface, Theme.Radius.Round)
	seal.AnchorPoint = Vector2.new(1, 0)
	seal.Position = UDim2.new(1, 4, 0, -4)
	seal.Size = UDim2.fromOffset(26, 24)
	seal.AutomaticSize = Enum.AutomaticSize.X
	seal.ZIndex = 3
	local padding = Instance.new("UIPadding")
	padding.PaddingLeft = UDim.new(0, 6)
	padding.PaddingRight = UDim.new(0, 6)
	padding.Parent = seal
	scope:Hydrate(seal)({
		BackgroundColor3 = scope:Computed(function(use)
			return tones[badge(use).Tone]
		end),
	})
	local amount = Kit.Label(seal, "Amount", "", Theme.TextSize.Small, Theme.Colors.Text)
	amount.Size = UDim2.new(0, 14, 1, 0)
	amount.AutomaticSize = Enum.AutomaticSize.X
	scope:Hydrate(amount)({
		Text = scope:Computed(function(use)
			return badge(use).Text
		end),
	})

	-- A troca é um botão redondo com a cor da próxima isca.
	local swap = huntButton(
		"BaitSwap",
		"BaitSwap",
		scope:Computed(function(use)
			local index: number = use(selected)
			return Color3.fromHex(Baits.List[index % #Baits.List + 1].Color)
		end),
		cycle
	)
	local arrows = Icons.new(swap.Face, "Swap", UDim2.fromScale(0.7, 0.7))
	arrows.AnchorPoint = Vector2.new(0.5, 0.5)
	arrows.Position = UDim2.fromScale(0.5, 0.5)

	-- No teclado, um quadro com a isca escolhida no lugar dos botões.
	local status = Kit.Panel(gui, "BaitStatus", Theme.Colors.Surface, Theme.Radius.Large)
	status.AnchorPoint = Vector2.new(1, 1)
	status.Position = UDim2.new(1, -19, 1, -19)
	status.Size = UDim2.fromOffset(260, 52)
	scope:Hydrate(status)({
		Visible = scope:Computed(function(use)
			return not use(touchButtons) and not use(carrying)
		end),
	})
	local dot = Kit.Panel(status, "Dot", Theme.Colors.Surface, Theme.Radius.Round)
	dot.AnchorPoint = Vector2.new(0, 0.5)
	dot.Position = UDim2.new(0, 12, 0.5, 0)
	dot.Size = UDim2.fromOffset(24, 24)
	scope:Hydrate(dot)({ BackgroundColor3 = scope:Computed(baitColor) })
	local words = Kit.Label(status, "Words", "", Theme.TextSize.Small, Theme.Colors.Text)
	words.Position = UDim2.fromOffset(48, 0)
	words.Size = UDim2.new(1, -56, 1, 0)
	words.TextXAlignment = Enum.TextXAlignment.Left
	scope:Hydrate(words)({
		Text = scope:Computed(function(use: any)
			local chosen = Baits.List[use(selected)]
			local count = use(stock)[chosen.Id] or 0
			local free = if not chosen.FreeEverySeconds
				then ""
				elseif use(freeIn) <= 0 then " · grátis"
				else ` · grátis em {math.ceil(use(freeIn))}s`
			return `Isca {chosen.DisplayName} x{count}{free}\nG joga · T troca`
		end),
	})

	MenuBar.Add({
		Name = "ShopButton",
		Id = "Shop",
		Order = 2,
		Label = "LOJA",
		Color = Theme.Colors.Warning,
		Icon = "Bag",
		Activated = shop.Toggle,
	})

	scope:New("Frame")({
		Name = "ShopPanel",
		Parent = shop.Gui,
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromOffset(340, shopHeight),
		Active = true,
		BackgroundColor3 = Color3.fromRGB(20, 24, 36),
		[Children] = {
			scope:New("UICorner")({ CornerRadius = UDim.new(0, 14) }),
			scope:New("TextLabel")({
				Size = UDim2.new(1, -70, 0, Modal.CloseSize),
				Position = UDim2.fromOffset(10, 6),
				BackgroundTransparency = 1,
				Font = Enum.Font.FredokaOne,
				TextSize = 20,
				TextXAlignment = Enum.TextXAlignment.Left,
				TextColor3 = Color3.fromRGB(0, 229, 255),
				Text = "Loja",
			}),
			scope:New("TextButton")({
				Name = "Close",
				AnchorPoint = Vector2.new(1, 0),
				Position = UDim2.new(1, -6, 0, 6),
				Size = UDim2.fromOffset(Modal.CloseSize, Modal.CloseSize),
				BackgroundColor3 = Color3.fromRGB(255, 90, 90),
				Font = Enum.Font.FredokaOne,
				TextSize = 20,
				TextColor3 = Color3.new(1, 1, 1),
				Text = "X",
				[OnEvent("Activated")] = shop.Close,
				[Children] = { scope:New("UICorner")({ CornerRadius = UDim.new(0, 8) }) } :: any,
			}),
			scope:New("Frame")({
				Name = "Rows",
				Size = UDim2.fromScale(1, 1),
				BackgroundTransparency = 1,
				[Children] = rows :: any,
			}),
		} :: any,
	})

	local function refreshFree()
		local readyAt = player:GetAttribute("FreeBaitReadyAt")
		freeIn:set(
			if type(readyAt) == "number" then math.max(0, readyAt - Workspace:GetServerTimeNow()) else 0
		)
	end
	task.spawn(function()
		while true do
			refreshFree()
			task.wait(0.25)
		end
	end)

	UserInputService.InputBegan:Connect(function(input, processed)
		if processed then
			return
		end
		if input.KeyCode == Enum.KeyCode.G then
			throw()
		elseif input.KeyCode == Enum.KeyCode.T then
			cycle()
		elseif input.KeyCode == Enum.KeyCode.B then
			shop.Toggle()
		end
	end)
end

return BaitController
