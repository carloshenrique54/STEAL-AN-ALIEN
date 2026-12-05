--!strict
-- NPC parado: um personagem R15 do Roblox vestido com itens do catálogo (preferência do jogo para
-- todo NPC). Só a raiz é ancorada, o pivô fica nos pés olhando para -Z e a animação parada é a
-- padrão do Roblox.

local Players = game:GetService("Players")

local IDLE = "rbxassetid://507766388"
local ATTEMPTS = 4
local RETRY_SECONDS = 4

export type Look = {
	-- Cores em hex: a pele e o que aparece onde a roupa não cobre.
	Skin: string,
	Under: string,
	Shirt: number,
	Pants: number,
	Hats: { number }?,
	Hair: { number }?,
	Face: { number }?,
	Scale: number?,
}

local CatalogNpc = {}

local function list(ids: { number }?): string
	local texts = {}
	if ids then
		for _, id in ids do
			table.insert(texts, tostring(id))
		end
	end
	return table.concat(texts, ",")
end

local function describe(look: Look): HumanoidDescription
	local skin = Color3.fromHex(look.Skin)
	local under = Color3.fromHex(look.Under)
	local description = Instance.new("HumanoidDescription")
	description.HeadColor = skin
	description.LeftArmColor = skin
	description.RightArmColor = skin
	description.TorsoColor = under
	description.LeftLegColor = under
	description.RightLegColor = under
	local scale = look.Scale or 1
	description.HeightScale = scale
	description.WidthScale = scale
	description.DepthScale = scale
	description.HeadScale = 1
	description.Shirt = look.Shirt
	description.Pants = look.Pants
	description.HatAccessory = list(look.Hats)
	description.HairAccessory = list(look.Hair)
	description.FaceAccessory = list(look.Face)
	return description
end

local function build(look: Look): Model
	local model = Players:CreateHumanoidModelFromDescriptionAsync(describe(look), Enum.HumanoidRigType.R15)
	local humanoid = model:FindFirstChildOfClass("Humanoid") :: Humanoid
	local root = model:FindFirstChild("HumanoidRootPart") :: BasePart
	for _, item in model:GetDescendants() do
		if item:IsA("BaseScript") then
			item:Destroy()
		elseif item:IsA("BasePart") then
			item.Anchored = item == root
			item.CanCollide = false
			item.CanQuery = false
			item.CanTouch = false
		end
	end
	humanoid.EvaluateStateMachine = false
	humanoid.RequiresNeck = false
	humanoid.BreakJointsOnDeath = false
	humanoid.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
	humanoid.HealthDisplayType = Enum.HumanoidHealthDisplayType.AlwaysOff
	if not humanoid:FindFirstChildOfClass("Animator") then
		Instance.new("Animator").Parent = humanoid
	end
	root.PivotOffset = CFrame.new(0, -(humanoid.HipHeight + root.Size.Y / 2), 0)
	model.PrimaryPart = root
	return model
end

local function idle(model: Model)
	local humanoid = model:FindFirstChildOfClass("Humanoid")
	local animator = humanoid and humanoid:FindFirstChildOfClass("Animator")
	if not animator then
		return
	end
	local animation = Instance.new("Animation")
	animation.AnimationId = IDLE
	local track = animator:LoadAnimation(animation)
	track.Looped = true
	track:Play()
end

-- Monta o NPC sem segurar quem chamou (o Roblox precisa baixar o personagem) e o entrega já em
-- `parent`. Se o pai sumir antes, ou se não der para montar, nada acontece.
-- `posed`: quem comanda as juntas é o cliente; sem Animator, nada disputa com ele.
function CatalogNpc.Spawn(
	name: string,
	look: Look,
	feet: CFrame,
	parent: Instance,
	ready: (() -> ())?,
	posed: boolean?
)
	task.spawn(function()
		for attempt = 1, ATTEMPTS do
			local ok, result = pcall(build, look)
			if ok then
				local model = result :: Model
				if parent.Parent then
					model.Name = name
					model:PivotTo(feet)
					if posed then
						local animator = model:FindFirstChildWhichIsA("Animator", true)
						if animator then
							animator:Destroy()
						end
					end
					model.Parent = parent
					if not posed then
						idle(model)
					end
					if ready then
						ready()
					end
				else
					model:Destroy()
				end
				return
			end
			warn(`CatalogNpc {name}: tentativa {attempt} falhou: {result}`)
			task.wait(RETRY_SECONDS)
		end
	end)
end

return CatalogNpc
