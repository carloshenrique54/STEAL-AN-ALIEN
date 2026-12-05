--!strict
-- Prévia da aparência: o avatar do jogador (ou um boneco simples) com a ferramenta na mão e a
-- mochila nas costas, num ViewportFrame que gira com o dedo ou o mouse.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")

local Rarities = require(ReplicatedStorage.Shared.Config.Rarities)
local Gear = require(ReplicatedStorage.Shared.Visual.Gear)

local FIELD_OF_VIEW = 40
-- Graus de giro por pixel arrastado.
local DRAG_SPEED = 0.6

export type Choice = { Tool: string, ToolColor: string, Pack: string, PackColor: string }
export type View = "Tool" | "Pack"

export type Preview = {
	-- Monta o boneco com a escolha.
	Show: (choice: Choice) -> (),
	-- Vira a câmera para a parte que está sendo escolhida.
	Look: (view: View) -> (),
}

-- Ângulo (0 = de frente), distância, altura do olhar e quanto ele avança para a frente do boneco.
local VIEWS: { [string]: { Yaw: number, Distance: number, Height: number, Forward: number } } = {
	Tool = { Yaw = -65, Distance = 12, Height = -0.4, Forward = 0.9 },
	Pack = { Yaw = 155, Distance = 10, Height = 0, Forward = 0 },
}

-- Para quando o personagem ainda não existe.
local function mannequin(): Model
	local model = Instance.new("Model")
	local function part(name: string, size: Vector3, at: Vector3, color: Color3): Part
		local new = Instance.new("Part")
		new.Name = name
		new.Size = size
		new.Position = at
		new.Color = color
		new.Material = Enum.Material.SmoothPlastic
		new.Parent = model
		return new
	end
	local suit = Color3.fromRGB(110, 124, 150)
	local skin = Color3.fromRGB(224, 180, 140)
	part("Torso", Vector3.new(2, 2, 1), Vector3.zero, suit)
	part("Head", Vector3.new(1.2, 1.2, 1.2), Vector3.new(0, 1.65, 0), skin).Shape = Enum.PartType.Ball
	part("Left Arm", Vector3.new(0.9, 2, 0.9), Vector3.new(-1.5, 0, 0), skin)
	part("Right Arm", Vector3.new(0.9, 2, 0.9), Vector3.new(1.5, 0, 0), skin)
	part("Left Leg", Vector3.new(0.9, 2, 0.9), Vector3.new(-0.5, -2, 0), suit)
	part("Right Leg", Vector3.new(0.9, 2, 0.9), Vector3.new(0.5, -2, 0), suit)
	return model
end

-- Cópia parada do avatar, na origem e olhando para -Z, sem o equipamento que já veste.
local function avatar(): Model
	local character = Players.LocalPlayer.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if not character or not root or not root:IsA("BasePart") then
		return mannequin()
	end
	local archivable = character.Archivable
	character.Archivable = true
	local copy = character:Clone()
	character.Archivable = archivable
	local copyRoot = copy and copy:FindFirstChild("HumanoidRootPart")
	if not copy or not copyRoot or not copyRoot:IsA("BasePart") then
		return mannequin()
	end
	for _, name in { Gear.ToolName, "BackpackVisual" } do
		local worn = copy:FindFirstChild(name)
		if worn then
			worn:Destroy()
		end
	end
	for _, item in copy:GetDescendants() do
		if item:IsA("BaseScript") or item:IsA("Sound") or item:IsA("BillboardGui") then
			item:Destroy()
		end
	end
	for _, item in copy:GetChildren() do
		Gear.HideBackAccessory(item)
	end
	copy.PrimaryPart = copyRoot
	copy:PivotTo(CFrame.identity)
	for _, item in copy:GetDescendants() do
		if item:IsA("BasePart") then
			item.Anchored = true
		end
	end
	return copy
end

local GearPreview = {}

function GearPreview.new(parent: GuiObject): Preview
	local frame = Instance.new("ViewportFrame")
	frame.Name = "Preview"
	frame.BackgroundTransparency = 1
	frame.Size = UDim2.fromScale(1, 1)
	frame.Active = true
	frame.Ambient = Color3.fromRGB(190, 194, 208)
	frame.LightColor = Color3.new(1, 1, 1)

	local world = Instance.new("WorldModel")
	world.Parent = frame
	local camera = Instance.new("Camera")
	camera.FieldOfView = FIELD_OF_VIEW
	camera.Parent = frame
	frame.CurrentCamera = camera
	frame.Parent = parent

	local view: View = "Tool"
	local yaw = VIEWS.Tool.Yaw

	local function aim()
		local spec = VIEWS[view]
		local focus = Vector3.new(0, spec.Height, -spec.Forward)
		local offset = CFrame.Angles(0, math.rad(yaw), 0) * Vector3.new(0, 1.4, -spec.Distance)
		camera.CFrame = CFrame.lookAt(focus + offset, focus)
		-- A luz acompanha a câmera: o lado que se vê está sempre claro.
		frame.LightDirection = camera.CFrame.LookVector + Vector3.new(0, -0.8, 0)
	end

	frame.InputBegan:Connect(function(input)
		local touch = input.UserInputType == Enum.UserInputType.Touch
		if not touch and input.UserInputType ~= Enum.UserInputType.MouseButton1 then
			return
		end
		local last = input.Position.X
		local moved = UserInputService.InputChanged:Connect(function(change: InputObject)
			if
				if touch then change == input else change.UserInputType == Enum.UserInputType.MouseMovement
			then
				yaw -= (change.Position.X - last) * DRAG_SPEED
				last = change.Position.X
				aim()
			end
		end)
		local ended: RBXScriptConnection
		ended = UserInputService.InputEnded:Connect(function(release: InputObject)
			if release == input or (not touch and release.UserInputType == input.UserInputType) then
				moved:Disconnect()
				ended:Disconnect()
			end
		end)
	end)

	local function show(choice: Choice)
		world:ClearAllChildren()
		local model = avatar()
		local hand, offset = Gear.HandOf(model)
		if hand then
			Gear.Tool(choice.Tool, choice.ToolColor, hand.CFrame * offset).Parent = model
		end
		local torso = Gear.TorsoOf(model)
		if torso then
			local capacity = Players.LocalPlayer:GetAttribute("BackpackCapacity")
			-- Duas bolinhas de exemplo, para ver como os aliens aparecem.
			local balls = { Color3.fromHex(Rarities.List[1].Color), Color3.fromHex(Rarities.List[3].Color) }
			local pack = Gear.Pack(
				choice.Pack,
				choice.PackColor,
				Gear.PackOrigin(torso),
				balls,
				if type(capacity) == "number" then capacity else #balls
			)
			pack.Parent = model
		end
		model.Parent = world
	end

	aim()
	return {
		Show = show,
		Look = function(to: View)
			view = to
			yaw = VIEWS[to].Yaw
			aim()
		end,
	}
end

return GearPreview
