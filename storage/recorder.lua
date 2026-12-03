-- storage.lua
-- by: MB 2026
--[[

the recorder register all the changes on a storage.
you can play the changes to a storage with the same data.
the recorder will verify the recording before playing it.
you can change the behaviur of the cheks to allow some warnings and fix them
if an edit is played but the storage don't have the data it will stop and won't commit the changes

]] local mecra = require("mecra")
local ltab = mecra.core.transport.ltab

local _M = {}

local function f()

end

local love = love or {}
local lcompress = (love.data or {}).compress
local ldecompress = (love.data or {}).decompress

local function compress(data)
    return lcompress("string", "zlib", data)
end

local function decompress(data)
    return ldecompress("string", "zlib", data)
end

local function rec_compress(data)
    if not ldecompress then
        return {
            data = data,
            compressed = false
        }
    end
    return {
        data = compress(data),
        compressed = true
    }
end

local function rec_decompress(data)
    if data.compressed then
        return decompress(data.data)
    end
    return data.data
end

-- maxData is the maximun amount of changes to record.
-- if the changes is bigger then maxData then the changes will be packed with ltab and then compressed if love is being used.
_M.ids = {
    create = 0,
    delete = 1,
    write = 2,
    reset = 3
}

local recorder = {}
recorder.__index = recorder

function _M.record(storage, maxData)
    local self = setmetatable({}, recorder)

    self.maxData = maxData

    self.compact = {}
    self.changes = {}

    storage.recorder = self

    return self, nil
end

function recorder:pack()
    local data = ltab.pack(self.changes)
    self.compact[#self.compact + 1] = data
    self.changes = {}
end

function recorder:getRecording(pointer)
    self:pack()
    local min, max = pointer, #self.compact
    local f = {}
    for i = min, max do
        f[i - min] = self.compact[i]
    end

    local d = ltab.pack(f)

    local data = rec_compress(d)

    return data, max - min
end

function recorder:record(_id, name, value, opts)
    local t = _M.ids[_id]
    if not t then
        return false
    end

    local f = {
        id = t,
        name = name
    }

    if t == _M.ids.create then
        f.value = value
        f.opts = opts
    end

    if t == _M.ids.write then
        f.value = value
    end

    self.changes[#self.changes + 1] = f

    if #self.changes > self.maxData then
        self:pack()
    end
end

function _M.unpack(data)
    data = rec_decompress(data)
    local tbl, err = ltab.unpack(data)

    if not tbl then
        return false, err, nil
    end

    local result = {}

    for i, raw in pairs(tbl) do
        local r, err = ltab.unpack(raw)
        if not r then
            return false, err, i
        end
        result[i] = r
    end

    return result, nil, nil
end

return _M
