--!strict
-- Figuras 3D num ViewportFrame: de uma espécie, com os modelos que o servidor deixa em
-- ReplicatedStorage.Portraits (PortraitService), ou de um item montado no cliente. Giram devagar
-- só enquanto aparecem; com "reduzir movimento" ficam paradas. Em sombra, é a espécie ainda não
-- descoberta.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Accessibility = require(script.Parent.Parent.State.Accessibility)

local FOLDER = "Portraits"
local FIELD_OF_VIEW = 30
-- Folga em volta do modelo.
local FRAMING = 1.08
-- Ângulo de partida (0 = de frente) e quanto balança para cada lado, em graus.
local YAW = -22
local SWAY = 38
local SPEED = 0.9
local SHADOW = Color3.fromRGB(70, 82, 108)

local Portrait = {}

type Live = { Frame: ViewportFrame, Aim: (degrees: number) -> (), Phase: number }

local live: { [ViewportFrame]: Live } = {}
local running = false
local count = 0

local function shown(frame: GuiObject): boolean
	local current: Instance? = frame
	local list: GuiObject? = nil
	while current do
		if current:IsA("ScreenGui") then
			if not current.Enabled then
				return false
			end
			break
		elseif current:IsA("GuiObject") then
			if not current.Visible then
				return false
			end
			if not list and current:IsA("ScrollingFrame") then
				list = current
			end
		end
		current = current.Parent
	end
	if not current then
		return false
	end
	if list then
		local top = list.AbsolutePosition.Y
		local y = frame.AbsolutePosition.Y
		return y + frame.AbsoluteSize.Y > top and y < top + list.AbsoluteSize.Y
	end
	return true
end

local function animate()
	if running then
		return
	end
	running = true
	RunService.RenderStepped:Connect(function()
		if Accessibility.ReducedMotion() then
			return
		end
		local clock = os.clock()
		for frame, entry in live do
			if shown(frame) then
				entry.Aim(YAW + math.sin(clock * SPEED + entry.Phase) * SWAY)
			end
		end
	end)
end

-- Quem está dormindo aparece de olhos abertos.
local function wake(body: Instance)
	for _, part in body:GetChildren() do
		if part:IsA("BasePart") and body:GetAttribute("Sleeper") == true then
			if part.Name == "Eye" then
				part.Transparency = 0
			elseif part.Name == "Shut" then
				part.Transparency = 1
			end
		end
	end
end

local function stage(parent: GuiObject, shadow: boolean): (ViewportFrame, WorldModel, Camera)
	local frame = Instance.new("ViewportFrame")
	frame.Name = "Portrait"
	frame.BackgroundTransparency = 1
	frame.Size = UDim2.fromScale(1, 1)
	frame.Ambient = Color3.fromRGB(190, 194, 208)
	frame.LightColor = Color3.new(1, 1, 1)
	if shadow then
		frame.ImageColor3 = SHADOW
		frame.Ambient = Color3.new(1, 1, 1)
	end

	local world = Instance.new("WorldModel")
	world.Parent = frame
	local camera = Instance.new("Camera")
	camera.FieldOfView = FIELD_OF_VIEW
	camera.Parent = frame
	frame.CurrentCamera = camera
	frame.Parent = parent
	frame.Destroying:Connect(function()
		live[frame] = nil
	end)
	return frame, world, camera
end

-- Enquadra o modelo, visto a partir de `yaw` graus, e o deixa balançando se não for sombra.
local function pose(frame: ViewportFrame, camera: Camera, model: Model, yaw: number, sway: boolean)
	local box, size = model:GetBoundingBox()
	local radius = math.max(size.X, size.Y, size.Z) / 2 * FRAMING
	local distance = radius / math.tan(math.rad(FIELD_OF_VIEW / 2))
	local focus = box.Position
	local function aim(degrees: number)
		-- A frente das figuras é -Z: a câmera fica desse lado.
		local offset = CFrame.Angles(0, math.rad(degrees), 0) * Vector3.new(0, radius * 0.45, -distance)
		camera.CFrame = CFrame.lookAt(focus + offset, focus)
		frame.LightDirection = camera.CFrame.LookVector + Vector3.new(0, -0.8, 0)
	end
	aim(yaw)
	if sway then
		count += 1
		live[frame] = {
			Frame = frame,
			Aim = function(offset: number)
				aim(yaw - YAW + offset)
			end,
			Phase = count * 1.7,
		}
		animate()
	end
end

-- Figura de um modelo montado na hora (itens do relógio), na origem.
function Portrait.model(parent: GuiObject, model: Model, yaw: number?): ViewportFrame
	local frame, world, camera = stage(parent, false)
	model.Parent = world
	pose(frame, camera, model, yaw or YAW, true)
	return frame
end

function Portrait.new(parent: GuiObject, speciesId: string, shadow: boolean): ViewportFrame
	local frame, world, camera = stage(parent, shadow)

	task.spawn(function()
		local folder = ReplicatedStorage:WaitForChild(FOLDER, 30)
		local template = folder and folder:WaitForChild(speciesId, 30)
		if not template or not frame.Parent then
			return
		end
		local model = Instance.new("Model")
		local body = template:Clone()
		body.Parent = model
		wake(body)
		model.Parent = world
		pose(frame, camera, model, YAW, not shadow)
	end)
	return frame
end

return Portrait
