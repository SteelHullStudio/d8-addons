-- d8-farming wake-up queue: each plant waits in a bucket of in-game minutes until its next stage, dry-out or check.
-- A tick takes only the buckets that are due; nothing loops over all plants. Pure Lua.

D8FarmingQueue = {}
D8FarmingQueue.__index = D8FarmingQueue

function D8FarmingQueue.new(bucketMinutes)
    return setmetatable({ size = math.max(1, tonumber(bucketMinutes) or 10), buckets = {}, due = {}, count = 0, lowest = nil }, D8FarmingQueue)
end

function D8FarmingQueue:remove(key)
    local d = self.due[key]
    if not d then return end
    self.due[key] = nil
    self.count = self.count - 1
    local b = math.floor(d / self.size)
    local set = self.buckets[b]
    if set then
        set[key] = nil
        if next(set) == nil then self.buckets[b] = nil end
    end
end

function D8FarmingQueue:add(key, minute)
    self:remove(key)
    self.due[key] = minute
    self.count = self.count + 1
    local b = math.floor(minute / self.size)
    local set = self.buckets[b]
    if not set then
        set = {}
        self.buckets[b] = set
    end
    set[key] = true
    if not self.lowest or b < self.lowest then self.lowest = b end
end

function D8FarmingQueue:dueOf(key) return self.due[key] end

-- At most max keys whose bucket is due by now (a plant may wake up to one bucket early: it is computed to now)
function D8FarmingQueue:popDue(now, max)
    local out, last, b = {}, math.floor(now / self.size), self.lowest
    if not b then return out end
    while b <= last do
        local set = self.buckets[b]
        if set then
            for key in pairs(set) do
                out[#out + 1] = key
                if #out >= max then break end
            end
            if #out >= max then break end
        end
        b = b + 1
    end
    for _, key in ipairs(out) do self:remove(key) end
    self.lowest = b   -- every bucket below b is empty now
    return out
end
