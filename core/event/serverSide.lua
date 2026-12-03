-- EVENT
-- serverSide.lua
-- by: MB 2026
local mecra = require("mecra")

local _M = {}

local config = mecra.config

local mchannel = mecra.core.transport.channel

local serialize = mecra.core.transport.serialize

local connection = mecra.core.connection

local router = mecra.core.transport.router

local function connect(self, manager, peer, rawdata)
    local client = self:newClient(peer)

	if not client then
		return true, nil
	end

    local routerPackage = self:packRouter()
    local channelPackage = self:packChannel()
	local storagePackage = self:packStorage()

    self:_send(client, mecra.payloadIds.handshake, {
        routerConfig = routerPackage,
        channelConfig = channelPackage,
		storageConfig = storagePackage,
    })

    manager:call("connect", self, client)

    return true, nil
end

local function disconnect(self, manager, client, rawdata)
	local code = client._disconnectCode or rawdata
    manager:call("disconnect", self, client, code)

	self:_pushCall("onPlayerLeave", client, code)

    self.connectionCount = self.connectionCount - 1
    local index = client.connection:index()
    local id = client.connection:id()

    self.clientsByIndex[index] = nil
    self.clientsById[id] = nil

    return true, nil
end

local function receive(self, manager, client, rawdata, channel)
	if not mchannel.channelExist(self, channel) then
		local err = "Channel [" .. tostring(channel) .. "] don't exist or not registred"
		self:_pushCall("errorOnReceive", server, err)
		return false, err
	end

    local mcha = mchannel.getMcha(self, channel)

    local info, err = serialize.unserialize(mcha, rawdata)
    if err then
        return false, err
    end

    local _id, data = info.id, info.data
    local sucess, err = router.dispatch(self, _id, client, data)
    if not sucess then
        return false, err
    end

    return true, nil
end

local function events(self, timeout, manager)
    local client, channel, mcha
    
    local event = self.host:service(timeout)
    if not event then
        return true
    end

    local _type, peer, rawdata, channel = event.type, event.peer, event.data, event.channel

    if _type == "connect" then
        local sucess, err = connect(self, manager, peer, rawdata)
        if not sucess then
            manager:error(err, mecra.errorLevels.error)
        end
        return false
    end

    client = self:getClientByIndex(peer:index())

    if _type == "disconnect" then
        local sucess, err = disconnect(self, manager, client, rawdata)
        if not sucess then
            manager:error(err, mecra.errorLevels.error)
        end
        return false
    end

    if _type == "receive" then
        local sucess, err = receive(self, manager, client, rawdata, channel)
        if not sucess then
            manager:error(err, mecra.errorLevels.error)
        end
        return false
    end

    return false
end

function _M.service(self, manager)

    local timeout = config.get("timeout_service")

    while true do
        if events(self, timeout, manager) then
			break
		end
    end
end

return _M
