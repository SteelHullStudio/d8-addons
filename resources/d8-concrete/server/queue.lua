-- d8-concrete time-bucketed queue: keys with a due time (in-game minutes) are
-- kept in buckets of a few minutes, so a tick only visits buckets that are due
-- and never loops over every curing block. Pure Lua (no natives).

D8ConcreteQueue = {}
D8ConcreteQueue.__index = D8ConcreteQueue

function D8ConcreteQueue.new(bucketMinutes)
    local q = setmetatable({}, D8ConcreteQueue)
    q.size = math.max(1, math.floor(tonumber(bucketMinutes) or 10))
    q.buckets = {}   -- bucket index -> { [key] = true }
    q.due = {}       -- key -> due minute
    q.count = 0
    q.cursor = nil   -- lowest bucket that may still hold due keys
    return q
end

function D8ConcreteQueue:bucketOf(minute)
    return math.floor(minute / self.size)
end

function D8ConcreteQueue:remove(key)
    local d = self.due[key]
    if d == nil then return false end
    local b = self:bucketOf(d)
    local set = self.buckets[b]
    if set then
        set[key] = nil
        if next(set) == nil then self.buckets[b] = nil end
    end
    self.due[key] = nil
    self.count = self.count - 1
    return true
end

--- Adds a key or moves it to a new due minute.
function D8ConcreteQueue:add(key, dueMinute)
    if self.due[key] ~= nil then self:remove(key) end
    local d = math.floor(tonumber(dueMinute) or 0)
    local b = self:bucketOf(d)
    local set = self.buckets[b]
    if not set then
        set = {}
        self.buckets[b] = set
    end
    set[key] = true
    self.due[key] = d
    self.count = self.count + 1
    if self.cursor == nil or b < self.cursor then self.cursor = b end
end

function D8ConcreteQueue:dueOf(key)
    return self.due[key]
end

local function lowestBucket(q)
    local low = nil
    for b in pairs(q.buckets) do
        if low == nil or b < low then low = b end
    end
    return low
end

--- Takes up to `max` keys that are due at `now` out of the queue and returns
--- them (earliest buckets first). Keys that are not due yet stay.
function D8ConcreteQueue:popDue(now, max)
    local out = {}
    if self.count == 0 then
        self.cursor = nil
        return out
    end
    max = max or math.huge
    local nowBucket = self:bucketOf(now)
    if self.cursor == nil then self.cursor = lowestBucket(self) end
    local b = self.cursor
    -- After a long jump (time set forward, first start) skip straight to the lowest bucket.
    local low = lowestBucket(self)
    if low ~= nil and (b == nil or low > b) then b = low end
    while b ~= nil and b <= nowBucket and #out < max do
        local set = self.buckets[b]
        if set then
            local keys = {}
            for k in pairs(set) do keys[#keys + 1] = k end
            table.sort(keys, function(x, y) return self.due[x] < self.due[y] end)
            for _, k in ipairs(keys) do
                if #out >= max then break end
                if self.due[k] <= now then
                    self:remove(k)
                    out[#out + 1] = k
                end
            end
        end
        if #out >= max then break end
        if b < nowBucket then
            b = b + 1
            if self.buckets[b] == nil then
                local nextLow = lowestBucket(self)
                if nextLow == nil then b = nil break end
                if nextLow > b then b = nextLow end
            end
        else
            break
        end
    end
    self.cursor = b
    return out
end
