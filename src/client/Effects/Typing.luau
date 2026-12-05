--!strict
-- O som de quem fala digitando: uma tecla macia a cada poucas letras. Usado nas falas dos aliens
-- (SpeechBox) e nas legendas da abertura.

local Audio = require(script.Parent.Parent.State.Audio)

-- "Apple Keyboard 91" e "49" (Pro Sound Effects, Creator Store): uma tecla macia.
local KEY_IDS = { 9113146615, 9113144154 }
-- Uma tecla a cada tantas letras, para não embolar.
local LETTERS_PER_KEY = 2
-- Teclas tocando ao mesmo tempo (cada uma dura menos de meio segundo).
local VOICES = 5
local KEY_VOLUME = 0.55

local Typing = {}

Typing.LettersPerSecond = 18

-- As teclas ficam dentro de `parent` (numa peça soam no mundo; numa tela, direto) e vão embora
-- com ele. A função devolvida recebe cada letra que apareceu.
function Typing.Keys(parent: Instance, maxDistance: number?): (letter: string, pitch: number) -> ()
	local keys: { Sound } = {}
	for index = 1, VOICES do
		local key = Instance.new("Sound")
		key.SoundId = `rbxassetid://{KEY_IDS[(index - 1) % #KEY_IDS + 1]}`
		key.Volume = KEY_VOLUME
		if maxDistance then
			-- Perto da câmera da cutscene o volume é cheio.
			key.RollOffMinDistance = 20
			key.RollOffMaxDistance = maxDistance
		end
		Audio.Add(key)
		key.Parent = parent
		table.insert(keys, key)
	end
	local typed = 0
	return function(letter: string, pitch: number)
		if letter == " " then
			return
		end
		if typed % LETTERS_PER_KEY == 0 then
			local key = keys[(typed // LETTERS_PER_KEY) % #keys + 1]
			key.PlaybackSpeed = pitch * (0.92 + math.random() * 0.16)
			key:Play()
		end
		typed += 1
	end
end

function Typing.Letters(text: string): { string }
	local letters: { string } = {}
	for _, code in utf8.codes(text) do
		table.insert(letters, utf8.char(code))
	end
	return letters
end

return Typing
