--!strict
-- Encenação local de um alien solto (hoje a aparição): o AlienMotionController aplica a altura e a
-- transparência, e o AlienAnimationController, os olhos, a bolha e o esticão. Só visual.
local InstanceMemory = require(game:GetService("ReplicatedStorage").Shared.Util.InstanceMemory)

export type Frame = {
	-- Deslocamento vertical, em alturas do corpo.
	Rise: number,
	Hidden: number,
	Stretch: number,
	-- Vazios: segue a animação normal.
	Awake: boolean?,
	Eyes: number?,
	-- Tamanho da bolha do dorminhoco; zero a esconde.
	Bubble: number?,
}

export type Script = {
	Seconds: number,
	Frame: (time: number, calm: boolean) -> Frame,
}

type Running = {
	Script: Script,
	Started: number,
	Calm: boolean,
}

local acts: { [BasePart]: Running } = {}

local AlienAct = {}

function AlienAct.Play(body: BasePart, performance: Script, calm: boolean)
	acts[body] = { Script = performance, Started = os.clock(), Calm = calm }
	InstanceMemory.Watch(acts, body)
end

function AlienAct.Stop(body: BasePart)
	acts[body] = nil
end

-- O Arpão interrompe a encenação na hora.
function AlienAct.Get(body: BasePart): Frame?
	local running = acts[body]
	if not running then
		return nil
	end
	local time = os.clock() - running.Started
	if time >= running.Script.Seconds or body:GetAttribute("ClaimedAt") ~= nil then
		acts[body] = nil
		return nil
	end
	return running.Script.Frame(time, running.Calm)
end

-- Quanto o corpo está desenhado fora do lugar agora.
function AlienAct.Offset(body: BasePart): Vector3
	local frame = AlienAct.Get(body)
	return if frame then Vector3.new(0, frame.Rise * body.Size.Y, 0) else Vector3.zero
end

return AlienAct
