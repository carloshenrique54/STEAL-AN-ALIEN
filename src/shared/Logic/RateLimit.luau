--!strict
-- Limite de frequência por chave (balde de fichas). Lógica pura: o relógio é passado por
-- quem chama, então é testável no Lune. Usado pelo Net para as remotes que vêm do cliente.

export type Limiter = {
	Allow: (self: Limiter, key: any, now: number) -> boolean,
	Remove: (self: Limiter, key: any) -> (),
}

local RateLimit = {}

-- perSecond: chamadas permitidas por segundo. burst: fichas guardadas (padrão = perSecond).
function RateLimit.new(perSecond: number, burst: number?): Limiter
	local capacity = burst or perSecond
	local buckets: { [any]: { Tokens: number, At: number } } = {}

	local self = {}

	function self.Allow(_: Limiter, key: any, now: number): boolean
		local bucket = buckets[key]
		if not bucket then
			bucket = { Tokens = capacity, At = now }
			buckets[key] = bucket
		end
		bucket.Tokens = math.min(capacity, bucket.Tokens + math.max(0, now - bucket.At) * perSecond)
		bucket.At = now
		if bucket.Tokens >= 1 then
			bucket.Tokens -= 1
			return true
		end
		return false
	end

	function self.Remove(_: Limiter, key: any)
		buckets[key] = nil
	end

	return self :: Limiter
end

return RateLimit
