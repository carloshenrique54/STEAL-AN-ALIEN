--!strict
-- Toma a tela para o menu e a abertura: esconde o resto da interface (inclusive a do Roblox),
-- desliga os prompts, os controles do boneco e os atalhos do jogo. A função devolvida desfaz.
-- As telas do próprio menu levam o atributo IntroGui antes de entrarem na PlayerGui.

local ContextActionService = game:GetService("ContextActionService")
local Players = game:GetService("Players")
local ProximityPromptService = game:GetService("ProximityPromptService")
local StarterGui = game:GetService("StarterGui")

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

local function hideScreens(playerGui: Instance): () -> ()
	local hidden: { [ScreenGui]: Hidden } = {}

	local function hide(child: Instance)
		if not child:IsA("ScreenGui") or child:GetAttribute(Takeover.Attribute) or hidden[child] then
			return
		end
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

	local added = playerGui.ChildAdded:Connect(hide)
	for _, child in playerGui:GetChildren() do
		hide(child)
	end

	return function()
		added:Disconnect()
		for screen, entry in hidden do
			entry.Watch:Disconnect()
			screen.Enabled = entry.Wanted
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
	local showScreens = hideScreens(player:WaitForChild("PlayerGui"))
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
		showScreens()
	end
end

return Takeover
