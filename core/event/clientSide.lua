-- EVENT
-- clientSide.lua
-- by: MB 2026
local mecra = require("mecra")

local _M = {}

local config = mecra.config

local mchannel = mecra.core.transport.channel

local serialize = mecra.core.transport.serialize

local connection = mecra.core.connection

local router = mecra.core.transport.router

local function connect(self, manager, peer, rawdata)
    self:setServer(peer)
    local server = self.server

    manager:call("connect", self, server)

    return true, nil
end

local function disconnect(self, manager, server, rawdata)
	local code = self._disconnectCode or rawdata
    manager:call("disconnect", self, server, code)

	self:_pushCall("onPlayerLeave", server, code)

    self.server = {
        connected = false
    }

    return true, nil
end

local function receive(self, manager, server, rawdata, channel)
	if not mchannel.channelExist(self, channel) then
		local err = "Channel [" .. tostring(channel) .. "] don't exist or not registred"
		self:_pushCall("errorOnReceive", server, err)
		return false, err
	end

    local mcha = mchannel.getMcha(self, channel)

    local info, err = serialize.unserialize(mcha, rawdata)

    if err then
        print("error unserialize", err)
        for i = 1, #rawdata do
            io.stdout:write(rawdata:byte(i, i) .. " ")
        end
        return false, err
    end

    local _id, data = info.id, info.data

    local sucess, err = router.dispatch(self, _id, server, data)
    if not sucess then
        print("error dispatch", sucess, err)

        return false, err
    end

    return true, nil
end

local function events(self, timeout, manager)
    local server, channel, mcha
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

    server = self.server

    if _type == "disconnect" then
        local sucess, err = disconnect(self, manager, server, rawdata)
        if not sucess then
            manager:error(err, mecra.errorLevels.error)
        end
        return false
    end

    if _type == "receive" then
        local sucess, err = receive(self, manager, server, rawdata, channel)
        if not sucess then
            manager:error(err, mecra.errorLevels.error)
        end
        return false
    end

    return
end

function _M.service(self, manager)
	if not self.tryConnect then
        return false
    end

    local timeout = config.get("timeout_service")

    while true do
        if events(self, timeout, manager) then
			break
		end
    end
	return true, nil
end

return _M
