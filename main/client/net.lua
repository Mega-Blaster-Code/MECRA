-- CLIENT
-- net.lua
-- by: MB 2026

local mecra = require("mecra")

local errorHandler = mecra.errorHandler

local config = mecra.config

local hgeneral = mecra.hgeneral

local storage = mecra.storage.storage

local router = mecra.core.transport.router

local henet = mecra.core.transport.henet

local mchannel = mecra.core.transport.channel

local serialize = mecra.core.transport.serialize

local connection = mecra.core.connection

local manager = mecra.core.event.manager

local _M = {}

local enet = require("enet")

local client = {}
client.__index = client

function _M.new(ip, port, name)
    local host, err, self = henet.newClientHost(client, ip, port, name)

    if err then
        return nil, err
    end

    self._CLIENT = true

    self.host = host

    self.payloadConfig = {}
    self.defaultConfig = {}

    -- server storage config
    self.serverConfig = {}
    self.publicStorage = storage.new() -- server and client
	self.privateStorage = storage.new() -- client only

	self.tryConnect = false

    self.server = {
        connected = false
    }

    self.manager = manager.new(self)
    self.manager.callbacks.connect = function(self, server)
        print("client: connect", server)
    end

    self.manager.callbacks.disconnect = function(self, server)
        print("client: disconnet", server)
    end

    mchannel.setChannels(self)
    router.setRouterConfig(self)

    return self
end

function client:connect(ip, port)
	self._disconnectCode = nil
    henet.setClientConnect(self, ip or self.ip, port or self.port)
	print("ADDRESS", self.address)
    self.host:connect(self.address, self.channel_count)
	self.tryConnect = true
end

-- defines the callback for router ids
-- the server will receive the id and the data from the client
-- it will then look for it within the standard payloadTypes
-- if nothing is found, it will search within the dynamic payloadTypes
-- opts:
-- {chat = {callback = ...}}
-- this only sets the callback, channel is given by the server.
-- the callback is a function that receives (client: table, data: string)
do
    local function f()
    end

    function client:setRouterConfig(opts)
        for name, info in pairs(opts) do
            self.defaultConfig[name] = {
                callback = info.callback or f
            }
        end
    end
end

-- opts:
-- {chat = {callback = ..., channel = 0}}
function client:getRouterConfig()
	local conf = {}
	for _id, info in pairs(self.dynamicRouters) do
		conf[info.name] = {
			id = _id,
			channel = info.channel,
		}
	end
    return conf
end

function client:getRouterId(name)
	if not router.routerExist(self, name) then
		return nil
	end
    return router.getRouterInfo(self, name).id
end

-- affter connect
function client:setServer(peer)
    local conn = connection.new(peer)
    local ip, port, _ = conn:getIpPort()
    self.server = {
        connected = true,
        connection = conn,
        ping = conn:getPing(),
        state = conn:getState(),
        address = conn:getAddress(),
        ip = ip,
        port = port
    }
end

function client:setStorageConfig(opts)
    self.privateStorage = storage.new()
    for key, opts in pairs(opts) do
        self.privateStorage:store(key, opts.value, opts)
    end
end

function client:_setPublicStorageConfig(opts)
    self.publicStorage = storage.new()
    for key, opts in pairs(opts) do
        self.publicStorage:store(key, opts.value, opts)
    end
end

function client:requestStorageChanges()
	local id = self:getRouterId("storage")
	self:_send(id, {
		changes = true,
	})
end

function client:requestStorageSnapshot()
	local id = self:getRouterId("storage")
	self:_send(id, {
		snapshot = true,
	})
end

-- internal use only
function client:_send(_id, data)
    if not self.server.connected or not self.tryConnect then
        return false, "not connected"
    end

	if not router.routerExist(self, _id) then
		return false, "Router does not exist or was not set by server"
	end

    local payloadInfo = router.getRouterInfo(self, _id)

    local mcha = mchannel.getMcha(self, payloadInfo.channel)

    local rawdata, err = serialize.serialize(mcha, _id, data)
    if err then
        return false, err
    end

    self.server.connection:send(rawdata, mcha)
end

-- external use only
function client:send(_id, data)
    if not self.server.connected or not self.tryConnect then
        return false, "not connected"
    end

    if _id < 4 then
        return false, "restricted router id " .. tostring(_id)
    end

    local sucess, result = self:_send(_id, data)

    return sucess, result
end

-- client is ready after handshake with server
function client:ready()
	if not self.host then
        return false
    end
	if not self.server.connected then
        return false
    end

	if not self.server._handshake then
        return false
    end

	if not self.tryConnect then
        return false
    end

	return true
end

function client:update(dt)
	
    if not self.host then
        return
    end

    if self.server.connected then
        local conn = self.server.connection

        self.server.ping = conn:getPing()
        self.server.state = conn:getState()
    end

    local sucess, err = self.manager:service()
    if err then
        print("ERROR SERVICE", err)
    end
    if self.manager:hadError() then
        while self.manager:hadError() do
            print("ERROR SERVICE", self.manager:popError().msg)
        end
    end
end

function client:close(errx)
    if not self.server.connected then
        return
    end
	errx = errx or errorHandler.new("CLIENT")
	self._disconnectCode = errx.code
    self.server.connection:close(errx.code)
end

return _M
