-- ACTIONS
-- handshake.lua
-- by: MB 2026
local mecra = require("mecra")

local router = require(mecra._cur_path .. ".router")

local mchannel = mecra.core.transport.channel

local function client(self, server, data)

    if type(data) ~= "table" then
        return false, "client sent wrong type/garbage for STORAGE"
    end

    if data.changes then
        if data.no_recorder then
            return true, nil
        end
        self.publicStorage:playRecording(data.changes)
        return true, nil
    end

    if data.snapshot then
        self.publicStorage:setSnapshot(data.snapshot)
        return true, nil
    end

    return true, nil
end

local function server(self, client, data)
    if type(data) ~= "table" then
        return false, "client sent wrong type/garbage for STORAGE"
    end

    local sid = self:getRouterId("storage")

    if data.changes then

        local recorder = client.storage.recorder
        if not recorder then
            self:_send(client, sid, {
                no_recorder = true
            })
            return true, nil
        end

        local changes, jump = recorder:getRecording(client.storagePointer)
        client.storagePointer = client.storagePointer + jump

        self:_send(client, sid, {
            changes = changes,
            no_recorder = false
        })

        return true, nil
    end

    if data.snapshot then
        local snapshot = client.storage:snapshot()

        self:_send(client, sid, {
            snapshot = snapshot
        })
        return true, nil
    end

    return true, nil
end

local function storage(soc, from, data)
    if soc._CLIENT then
        return client(soc, from, data)
    end
    if soc._SERVER then
        return server(soc, from, data)
    end
    return true, nil
end

return storage
