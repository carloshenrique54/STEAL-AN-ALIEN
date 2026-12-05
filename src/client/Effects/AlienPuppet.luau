--!strict
-- Cópia local de um alien para as cenas (captura e fuga): não é animada pelo jogo nem vista pelos
-- outros. Também os efeitos soltos: estouro de partículas e balão de texto.

local CollectionService = game:GetService("CollectionService")
local Debris = game:GetService("Debris")
local Workspace = game:GetService("Workspace")

local Audio = require(script.Parent.Parent.State.Audio)

export type Puppet = {
	Model: Model,
	Root: BasePart,
}

local AlienPuppet = {
	Sparkle = "rbxasset://textures/particles/sparkles_main.dds",
	Smoke = "rbxasset://textures/particles/smoke_main.dds",
}

-- Sem pai: quem usa decide quando ele aparece.
function AlienPuppet.Copy(alien: BasePart): Puppet
	local root = alien:Clone()
	root.Name = "Puppet"
	for _, tag in CollectionService:GetTags(root) do
		CollectionService:RemoveTag(root, tag)
	end
	local label = root:FindFirstChild("Label")
	if label then
		label:Destroy()
	end
	root.Anchored = true
	local model = Instance.new("Model")
	model.Name = "AlienPuppet"
	root.Parent = model
	model.PrimaryPart = root
	return { Model = model, Root = root }
end

-- Só os dorminhocos têm duas caras: de olhos abertos ou dormindo com a bolha.
function AlienPuppet.SetAwake(root: BasePart, awake: boolean)
	if root:GetAttribute("Sleeper") ~= true then
		return
	end
	for _, part in root:GetChildren() do
		if not part:IsA("BasePart") then
			continue
		end
		local rest = part:GetAttribute("Opacity")
		local opacity = if type(rest) == "number" then rest else 0
		if part.Name == "Eye" or part.Name == "Pupil" then
			part.Transparency = if awake then 0 else 1
		elseif part.Name == "Shut" or part.Name == "Bubble" then
			part.Transparency = if awake then 1 else opacity
		end
	end
end

local function holder(position: Vector3, seconds: number): BasePart
	local part = Instance.new("Part")
	part.Name = "SceneFx"
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.Transparency = 1
	part.Size = Vector3.one
	part.Position = position
	part.Parent = Workspace
	Debris:AddItem(part, seconds)
	return part
end

function AlienPuppet.Burst(position: Vector3, texture: string, color: Color3, size: number, count: number)
	local emitter = Instance.new("ParticleEmitter")
	emitter.Texture = texture
	emitter.Color = ColorSequence.new(color)
	emitter.Size = NumberSequence.new(size, 0)
	emitter.Transparency = NumberSequence.new(0.1, 1)
	emitter.Lifetime = NumberRange.new(0.4, 0.9)
	emitter.Speed = NumberRange.new(5, 11)
	emitter.Drag = 4
	emitter.SpreadAngle = Vector2.new(180, 180)
	emitter.Enabled = false
	emitter.Parent = holder(position, 1.5)
	emitter:Emit(count)
end

-- Som no ponto, cortado depois de `seconds`.
function AlienPuppet.Sound(position: Vector3, id: number, volume: number, seconds: number)
	local sound = Instance.new("Sound")
	sound.SoundId = `rbxassetid://{id}`
	sound.Volume = volume
	sound.RollOffMinDistance = 12
	sound.RollOffMaxDistance = 90
	Audio.Add(sound)
	sound.Parent = holder(position, seconds)
	sound:Play()
end

function AlienPuppet.Say(position: Vector3, text: string, color: Color3, seconds: number)
	local gui = Instance.new("BillboardGui")
	gui.Size = UDim2.fromScale(5, 2.2)
	gui.AlwaysOnTop = true
	local label = Instance.new("TextLabel")
	label.Size = UDim2.fromScale(1, 1)
	label.BackgroundTransparency = 1
	label.Font = Enum.Font.FredokaOne
	label.TextScaled = true
	label.TextColor3 = color
	label.TextStrokeTransparency = 0
	label.Text = text
	label.Parent = gui
	gui.Parent = holder(position, seconds)
end

return AlienPuppet
