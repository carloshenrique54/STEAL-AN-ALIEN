--!strict
-- Pose local de um alien durante o minigame (pular, correr para o lado, sumir). Só visual:
-- o AlienMotionController aplica por cima da posição de fuga.

-- Recebe a posição normal; devolve a posição desenhada e a transparência (0 a 1).
export type Pose = (base: Vector3) -> (Vector3, number)

local poses: { [BasePart]: Pose } = {}

local AlienPose = {}

function AlienPose.Set(alien: BasePart, pose: Pose?)
	poses[alien] = pose :: any
end

function AlienPose.Get(alien: BasePart): Pose?
	return poses[alien]
end

return AlienPose
