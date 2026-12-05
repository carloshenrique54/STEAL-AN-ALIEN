--!strict
-- Toma a tela para o menu e a abertura: esconde o resto da interface (inclusive a do Roblox e
-- os letreiros do mundo), desliga os prompts, os controles do boneco e os atalhos do jogo. A
-- função devolvida desfaz. O que é do próprio menu leva o atributo IntroGui antes de entrar.

local ContextActionService = game:GetService("ContextActionService")
local Players = game:GetService("Players")
local ProximityPromptService = game:GetService("ProximityPromptService")
local StarterGui = game:GetService("StarterGui")
local Workspace = game:GetService("Workspace")

local SINK_ACTION = "IntroSink"
local GAME_KEYS = {
	Enum.KeyCode.F,
	Enum.KeyCode.G,
	Enum.KeyCode.T,
	Enum.KeyCode.B,
	Enum.KeyCode.L,
	Enum.KeyCode.K,
	Enum.KeyCode.H,
	Enum.KeyCode.V,
	Enum.KeyCode.M,
	Enum.KeyCode.P,
	Enum.KeyCode.R,
	Enum.KeyCode.E,
	Enum.KeyCode.Q,
	Enum.KeyCode.X,
	Enum.KeyCode.C,
	Enum.KeyCode.One,
	Enum.KeyCode.Two,
	Enum.KeyCode.Three,
}

type Hidden = { Wanted: boolean, Watch: RBXScriptConnection }

local Takeover = {}

Takeover.Attribute = "IntroGui"

-- Desliga as telas (ou letreiros) de uma classe: as que já existem e as que chegarem.
local function hideLayers(class: string, existing: { Instance }, arriving: RBXScriptSignal): () -> ()
	local hidden: { [any]: Hidden } = {}

	local function hide(instance: Instance)
		if not instance:IsA(class) or instance:GetAttribute(Takeover.Attribute) or hidden[instance] then
			return
		end
		local child = instance :: LayerCollector
		local entry: Hidden
		entry = {
			Wanted = child.Enabled,
			-- Quem tentar religar a tela por baixo do menu só deixa o pedido anotado.
			Watch = child:GetPropertyChangedSignal("Enabled"):Connect(function()
				if child.Enabled then
					entry.Wanted = true
					child.Enabled = false
				end
			end),
		}
		hidden[child] = entry
		child.Enabled = false
	end

	local added = arriving:Connect(hide)
	for _, instance in existing do
		hide(instance)
	end

	return function()
		added:Disconnect()
		for layer, entry in hidden do
			entry.Watch:Disconnect()
			layer.Enabled = entry.Wanted
		end
		table.clear(hidden)
	end
end

local function hideCoreGui(): () -> ()
	local shown: { Enum.CoreGuiType } = {}
	for _, kind in Enum.CoreGuiType:GetEnumItems() do
		if kind == Enum.CoreGuiType.All then
			continue
		end
		pcall(function()
			if StarterGui:GetCoreGuiEnabled(kind) then
				StarterGui:SetCoreGuiEnabled(kind, false)
				table.insert(shown, kind)
			end
		end)
	end
	return function()
		for _, kind in shown do
			pcall(function()
				StarterGui:SetCoreGuiEnabled(kind, true)
			end)
		end
	end
end

local function freezeControls(player: Player): () -> ()
	local released = false
	local controls: any = nil
	task.spawn(function()
		local module = player:WaitForChild("PlayerScripts"):WaitForChild("PlayerModule", 30)
		if not module then
			return
		end
		local ok, result = pcall(function()
			return (require :: any)(module):GetControls()
		end)
		if ok and not released then
			controls = result
			controls:Disable()
		end
	end)
	return function()
		released = true
		if controls then
			controls:Enable()
		end
	end
end

function Takeover.Begin(): () -> ()
	local player = Players.LocalPlayer
	local playerGui = player:WaitForChild("PlayerGui")
	local showScreens = hideLayers("ScreenGui", playerGui:GetChildren(), playerGui.ChildAdded)
	local showSigns = hideLayers("BillboardGui", Workspace:GetDescendants(), Workspace.DescendantAdded)
	local showCoreGui = hideCoreGui()
	local unfreeze = freezeControls(player)
	local prompts = ProximityPromptService.Enabled
	ProximityPromptService.Enabled = false
	ContextActionService:BindActionAtPriority(SINK_ACTION, function()
		return Enum.ContextActionResult.Sink
	end, false, Enum.ContextActionPriority.High.Value + 100, table.unpack(GAME_KEYS))

	return function()
		ContextActionService:UnbindAction(SINK_ACTION)
		ProximityPromptService.Enabled = prompts
		unfreeze()
		showCoreGui()
		showSigns()
		showScreens()
	end
end

return Takeover
