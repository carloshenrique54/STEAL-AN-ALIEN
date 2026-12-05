--!strict
-- Puxão no cliente: quadro da captura, cabo, selos de acerto e erro, cartaz do resultado
-- (desenho em client/Minigames/Board) e os comandos do minigame do alien arpoado. Só envia
-- intenções (PullInput); quem simula e decide é o servidor. O desenho de cada minigame fica em
-- client/Minigames/Views.
-- No toque há botões em volta do pulo; no teclado e mouse: E ou clique, Q/E no Cabo de guerra
-- e 1/2/3 no Cadê ele?.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local Rarities = require(ReplicatedStorage.Shared.Config.Rarities)
local Species = require(ReplicatedStorage.Shared.Config.Species)
local Format = require(ReplicatedStorage.Shared.Util.Format)
local Gear = require(ReplicatedStorage.Shared.Visual.Gear)

local Cable = require(script.Parent.Parent.Effects.Cable)
local CaptureSounds = require(script.Parent.Parent.Effects.CaptureSounds)
local Board = require(script.Parent.Parent.Minigames.Board)
local Views = require(script.Parent.Parent.Minigames.Views)
local NetClient = require(script.Parent.Parent.Net.NetClient)
local AlienPose = require(script.Parent.Parent.State.AlienPose)
local InputMode = require(script.Parent.Parent.State.InputMode)
local PullState = require(script.Parent.Parent.State.PullState)
local TouchSlots = require(script.Parent.Parent.State.TouchSlots)
local Icons = require(script.Parent.Parent.UI.Icons)
local Kit = require(script.Parent.Parent.UI.Kit)
local Plate = require(script.Parent.Parent.UI.Plate)
local Theme = require(script.Parent.Parent.UI.Theme)

local CYAN = Color3.fromRGB(0, 229, 255)
local GREEN = Color3.fromRGB(90, 230, 120)
local YELLOW = Color3.fromRGB(255, 205, 40)
local RED = Color3.fromRGB(255, 70, 70)
local FLASH_SECONDS = 0.2
local WORD_SECONDS = 0.7
local RESULT_SECONDS = 1.8
local GO_SECONDS = 0.4
local CHOICE_SIZE = 72

-- O que mantém um comando apertado: tecla, "mouse" ou o toque (InputObject).
type Source = any

type Session = {
	Kind: Views.Kind,
	View: Views.View,
	Root: Folder,
	Board: Board.Board,
	StartsAt: number,
	FlashUntil: number,
	FlashGood: boolean,
	Choices: Frame?,
	Buttons: { [number]: TextButton },
	Actions: { [number]: Kit.Button },
	Slots: { [number]: string },
	Held: { [number]: Source },
	Alien: BasePart,
	Cable: Cable.Cable?,
	Progress: number,
	-- Para o cartaz do resultado (o alien some quando é capturado).
	Species: string,
	Name: string,
	Color: Color3,
}

local KEYS: { [string]: { [Enum.KeyCode]: number } } = {
	hold = { [Enum.KeyCode.E] = 1 },
	tap = { [Enum.KeyCode.E] = 1 },
	sides = { [Enum.KeyCode.Q] = 2, [Enum.KeyCode.E] = 3 },
	choice = {
		[Enum.KeyCode.One] = 1,
		[Enum.KeyCode.Two] = 2,
		[Enum.KeyCode.Three] = 3,
		[Enum.KeyCode.KeypadOne] = 1,
		[Enum.KeyCode.KeypadTwo] = 2,
		[Enum.KeyCode.KeypadThree] = 3,
	},
}

local MinigameController = {}

-- Vermelho no começo, amarelo no meio, verde quase lá.
local function progressColor(progress: number): Color3
	if progress < 0.5 then
		return RED:Lerp(YELLOW, progress * 2)
	end
	return YELLOW:Lerp(GREEN, (progress - 0.5) * 2)
end

function MinigameController:Start()
	local gui = Instance.new("ScreenGui")
	gui.Name = "MinigameHud"
	gui.ResetOnSpawn = false
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	gui.DisplayOrder = 2
	gui.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")

	local session: Session? = nil
	local touch = false
	local slots: any = nil

	-- Ajusta tudo à tela e ao jeito de jogar (também no meio de um puxão).
	local function layout()
		local current = session
		if not current then
			return
		end
		local panel = current.Board.Panel
		local choices = current.Choices
		if touch then
			-- No topo, longe dos polegares (os menus somem no puxão).
			panel.AnchorPoint = Vector2.new(0.5, 0)
			panel.Position = UDim2.new(0.5, 0, 0, 8)
			panel.Size = UDim2.new(1, -430, 0, Board.TouchHeight)
		else
			panel.AnchorPoint = Vector2.new(0.5, 1)
			panel.Position = UDim2.new(0.5, 0, 1, if choices then -(CHOICE_SIZE + 24) else -16)
			panel.Size = UDim2.fromOffset(Board.Width, Board.Height)
		end
		current.Board.Arrange(touch)
		for code, control in current.Buttons do
			control.Visible = touch
			if slots then
				local slot = slots[current.Slots[code]]
				control.Position = TouchSlots.Position(slot)
				control.Size = TouchSlots.Size(slot)
			end
		end
	end

	InputMode.Observe(function(value)
		touch = value
		layout()
	end)
	TouchSlots.Observe(function(value)
		slots = value
		layout()
	end)

	local function paint(current: Session)
		for code, action in current.Actions do
			local held = current.Held[code] ~= nil
			action.Face.BackgroundColor3 = if held then Theme.Colors.Light else Theme.Colors.Accent
			action.SetPressed(held)
		end
	end

	local function press(code: number, source: Source)
		local current = session
		if not current then
			return
		end
		local mode = current.Kind.Mode
		if mode == "choice" then
			NetClient.Send("PullInput", code)
			return
		end
		if current.Held[code] then
			return
		end
		current.Held[code] = source
		NetClient.Send("PullInput", code)
		paint(current)
	end

	local function release(matches: (source: Source) -> boolean)
		local current = session
		if not current then
			return
		end
		for code, source in current.Held do
			if not matches(source) then
				continue
			end
			current.Held[code] = nil
			-- Nos toques soltar não é um comando; segurando, volta ao outro lado se houver.
			if current.Kind.Mode ~= "tap" then
				local other = next(current.Held)
				NetClient.Send("PullInput", other or 0)
			end
		end
		paint(current)
	end

	local function pressedBy(control: GuiButton, code: number)
		control.InputBegan:Connect(function(input)
			if input.UserInputType == Enum.UserInputType.Touch then
				press(code, input)
			elseif input.UserInputType == Enum.UserInputType.MouseButton1 then
				press(code, "mouse")
			end
		end)
	end

	-- No puxão o caçador fica virado para o alien; no fim o corpo volta a virar com o andar.
	local function face(free: boolean)
		local character = Players.LocalPlayer.Character
		local humanoid = character and character:FindFirstChildOfClass("Humanoid")
		if humanoid then
			humanoid.AutoRotate = free
		end
	end

	local function turnTo(target: Vector3, dt: number)
		local character = Players.LocalPlayer.Character
		local humanoid = character and character:FindFirstChildOfClass("Humanoid")
		local root = character and character:FindFirstChild("HumanoidRootPart")
		if not humanoid or humanoid.PlatformStand or humanoid.Sit or not root or not root:IsA("BasePart") then
			return
		end
		local flat = Vector3.new(target.X, root.Position.Y, target.Z)
		if (flat - root.Position).Magnitude > 1 then
			local goal = CFrame.lookAt(root.Position, flat)
			root.CFrame = root.CFrame:Lerp(goal, math.min(1, dt * 12))
		end
	end

	local function stop()
		local current = session
		if not current then
			return
		end
		session = nil
		AlienPose.Set(current.Alien, nil)
		current.Alien:SetAttribute("Noise", nil)
		if current.Cable then
			current.Cable:Destroy()
		end
		current.Root:Destroy()
		face(true)
		PullState.Set(false)
	end

	local function start(alien: BasePart, kind: Views.Kind, setup: any, state: any)
		stop()
		local root = Instance.new("Folder")
		root.Name = "Pull"
		root.Parent = gui

		local speciesId = alien:GetAttribute("Species")
		local species = Species.ById[if type(speciesId) == "string" then speciesId else ""]
		local rarity = if species then Rarities.ById[species.Rarity] else nil
		local rarityColor = if rarity then Color3.fromHex(rarity.Color) else CYAN
		local alienName = if species then species.DisplayName else "Alien"
		local rarityName = if rarity then rarity.DisplayName else ""

		local board = Board.new(root, {
			SpeciesId = if species then species.Id else "",
			Name = alienName,
			Rarity = Format.Upper(rarityName),
			Color = rarityColor,
			Instruction = kind.Title,
			Keys = kind.KeyHint,
		})

		local buttons: { [number]: TextButton } = {}
		local actions: { [number]: Kit.Button } = {}
		local buttonSlots: { [number]: string } = {}
		-- `content` é o texto do botão; `icon`, o desenho que o substitui.
		local function actionButton(code: number, name: string, content: string, icon: string?, slot: string)
			local action = Kit.Button(root, name, Theme.Colors.Accent, Theme.Radius.Round)
			action.Root.AnchorPoint = Vector2.new(1, 1)
			if icon then
				local drawing = Icons.new(action.Face, icon, UDim2.fromScale(0.55, 0.55))
				drawing.AnchorPoint = Vector2.new(0.5, 0.5)
				drawing.Position = UDim2.fromScale(0.5, 0.5)
			else
				local words =
					Kit.Label(action.Face, "Label", content, Theme.TextSize.Title, Theme.Colors.Text)
				words.Size = UDim2.fromScale(1, 1)
			end
			pressedBy(action.Root, code)
			buttons[code] = action.Root
			actions[code] = action
			buttonSlots[code] = slot
		end

		local choiceRow: Frame? = nil
		local choices: { TextButton } = {}
		if kind.Mode == "sides" then
			actionButton(2, "PullLeftButton", "", "Left", "PullLeft")
			actionButton(3, "PullRightButton", "", "Right", "PullRight")
		elseif kind.Mode == "choice" then
			local row = Plate.Box(root, "Choices", 0, 0, CHOICE_SIZE * 3 + 20, CHOICE_SIZE)
			row.Position = UDim2.new(0.5, 0, 1, -16)
			row.AnchorPoint = Vector2.new(0.5, 1)
			for index = 1, 3 do
				local choice = Instance.new("TextButton")
				choice.Name = `Choice{index}`
				choice.AutoButtonColor = false
				choice.Font = Enum.Font.FredokaOne
				choice.TextSize = 28
				choice.TextColor3 = Theme.Colors.Light
				choice.Text = tostring(index)
				-- Contorno na cor da raridade, como o quadro.
				local edge = Plate.Paint(choice, Plate.Slot, 14, rarityColor)
				edge.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
				choice.Parent = row
				choice.Position = UDim2.fromOffset((index - 1) * (CHOICE_SIZE + 10), 0)
				choice.Size = UDim2.fromOffset(CHOICE_SIZE, CHOICE_SIZE)
				pressedBy(choice, index)
				choices[index] = choice
			end
			choiceRow = row
		else
			actionButton(1, "PullButton", "PUXAR", nil, "Pull")
		end

		local character = Players.LocalPlayer.Character
		local humanoidRoot = character and character:FindFirstChild("HumanoidRootPart")
		-- O cabo sai do bocal da ferramenta na mão; sem ela, do corpo.
		local tool = character and character:FindFirstChild(Gear.ToolName)
		local muzzle = tool and tool:FindFirstChild(Gear.MuzzleName)
		local source = if muzzle and muzzle:IsA("BasePart") then muzzle else humanoidRoot
		local toolId = Players.LocalPlayer:GetAttribute("GearTool")
		local cable = if source and source:IsA("BasePart")
			then Cable.new(source, alien, if type(toolId) == "string" then toolId else nil)
			else nil

		local held: { [number]: Source } = {}
		local view = kind.Create({
			Setup = setup,
			State = state,
			Indicator = board.Indicator,
			Alien = alien,
			Species = if species then species.Id else "",
			Choices = choices,
			Held = function(code)
				return held[code] ~= nil
			end,
			SetJerking = function(jerking)
				PullState.SetJerking(jerking)
				if cable then
					cable:SetJerking(jerking)
				end
			end,
			Flash = function(good, word)
				local current = session
				if current then
					current.FlashGood = good
					current.FlashUntil = os.clock() + FLASH_SECONDS
				end
				if word then
					local y = if touch
						then UDim2.new(0.5, 0, 0, Board.TouchHeight + 34)
						else UDim2.new(
							0.5,
							0,
							1,
							-(Board.Height + if choiceRow then CHOICE_SIZE + 60 else 50)
						)
					Board.Stamp(gui, word, good, y, WORD_SECONDS)
				end
			end,
		})

		session = {
			Kind = kind,
			View = view,
			Root = root,
			Board = board,
			StartsAt = if type(setup.StartedAt) == "number" then setup.StartedAt else 0,
			FlashUntil = 0,
			FlashGood = false,
			Species = if species then species.Id else "",
			Name = alienName,
			Color = rarityColor,
			Choices = choiceRow,
			Buttons = buttons,
			Actions = actions,
			Slots = buttonSlots,
			Held = held,
			Alien = alien,
			Cable = cable,
			Progress = 0,
		}
		layout()
		face(false)
		PullState.Set(true)
	end

	NetClient.On("PullStarted", function(alien: any, behavior: any, setup: any, state: any)
		local kind = if type(behavior) == "string" then Views[behavior] else nil
		if typeof(alien) ~= "Instance" or not alien:IsA("BasePart") or not kind then
			return
		end
		if type(setup) == "table" and type(state) == "table" then
			start(alien, kind, setup, state)
		end
	end)

	NetClient.On("PullProgress", function(progress: any, state: any)
		local current = session
		if current and type(progress) == "number" and type(state) == "table" then
			current.Progress = progress
			current.View.OnState(state)
		end
	end)

	NetClient.On("PullEnded", function(result: any, perfect: any, bonus: any)
		local current = session
		if current then
			local captured = result == "Captured"
			local flawless = captured and perfect == true
			local headline = if flawless
				then "CAPTURA PERFEITA!"
				elseif captured then "CAPTURADO!"
				elseif result == "Broken" then "O CABO ARREBENTOU!"
				else "ESCAPOU!"
			local detail = if type(bonus) == "number" and bonus > 0
				then `+{Format.Number(bonus)} Gosma`
				elseif captured then "Foi para a mochila."
				else "Fica para a próxima."
			Board.Result(gui.Parent :: Instance, {
				SpeciesId = current.Species,
				Name = current.Name,
				Color = current.Color,
				Headline = headline,
				Detail = detail,
				Captured = captured,
				Perfect = flawless,
			}, RESULT_SECONDS)
			CaptureSounds.Play(captured, flawless)
		end
		stop()
	end)

	UserInputService.InputBegan:Connect(function(input, processed)
		local current = session
		if processed or not current then
			return
		end
		local code = KEYS[current.Kind.Mode][input.KeyCode]
		if code then
			press(code, input.KeyCode)
		elseif input.UserInputType == Enum.UserInputType.MouseButton1 then
			-- O toque fica de fora: arrastar o dedo é para girar a câmera.
			if current.Kind.Mode == "hold" or current.Kind.Mode == "tap" then
				press(1, "mouse")
			end
		end
	end)

	-- Soltar em qualquer lugar da tela vale.
	UserInputService.InputEnded:Connect(function(input)
		release(function(source)
			if source == "mouse" then
				return input.UserInputType == Enum.UserInputType.MouseButton1
			end
			return source == input or source == input.KeyCode
		end)
	end)

	RunService.RenderStepped:Connect(function(dt: number)
		local current = session
		if not current then
			return
		end
		turnTo(current.Alien.Position, dt)
		local board = current.Board
		local shown = board.Fill.Size.X.Scale
		shown += (current.Progress - shown) * math.min(1, dt * 15)
		board.Fill.Size = UDim2.fromScale(shown, 1)
		local flashing = os.clock() < current.FlashUntil
		board.Fill.BackgroundColor3 = if flashing
			then (if current.FlashGood then GREEN else RED)
			else progressColor(shown)
		board.Bar.BackgroundColor3 = if flashing and not current.FlashGood then RED else Plate.Slot

		local now = Workspace:GetServerTimeNow()
		board.Overlay.Visible = now < current.StartsAt + GO_SECONDS
		if now >= current.StartsAt then
			board.Overlay.Text = "VAI!"
			board.Overlay.TextColor3 = GREEN
			board.Overlay.BackgroundTransparency = 1
		else
			board.Overlay.Text = "PREPARE-SE!"
		end
		current.View.Step(now, dt)
		if current.Cable then
			current.Cable:Step(os.clock())
		end
	end)
end

return MinigameController
