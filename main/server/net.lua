-- SERVER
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

local server = {}
server.__index = server

function _M.new(ip, port, name, password)
    local host, err, self = henet.newServerHost(server, ip, port, name, password)

    if err then
        return nil, err
    end

    self._SERVER = true

    self.host = host

    self.connectionCount = 0

    self.payloadConfig = {}

    -- default config of each client
    self.clientStorage = {
        storage = {},
        record = false
    }

    self.clientsByIndex = {}
    self.clientsById = {}

    self.globalStorage = storage.new()

    self.manager = manager.new(self)
    self.manager.callbacks.connect = function(self, client)
        print("server: connect", client)
    end

    self.manager.callbacks.disconnect = function(self, client)
        print("server: disconnect", client)
    end

    self:setChannels()

	self._opened = false

    return self
end

function server:open(to)
	self._opened = true
end

function server:getConnectionCount()
    return self.connectionCount
end

-- set the default local storage for each client
function server:setClientStorage(opts, record)
    self.clientStorage.record = record
    for name, storOpts in pairs(opts) do
        self.clientStorage.storage[name] = storOpts
    end
end

-- the firts channel is for internal use only
function server:setChannels(opts)
    opts = opts or {}
    for i, v in pairs(opts) do
        if i == 0 then
            return false, "Can't edit internal channel spec"
        end
    end
    return mchannel.setChannels(self, opts)
end

-- defines the callback for router ids
-- the server will receive the id and the data from the client
-- it will then look for it within the standard payloadTypes
-- if nothing is found, it will search within the dynamic payloadTypes
-- opts:
-- {chat = {callback = ..., channel = 0}}
-- the callback is a function that receives (client: table, data: string)
function server:setRouterConfig(opts)
    for name, conf in pairs(opts) do
        if conf.channel == 0 then
            return false, "Router id can't use channel 0"
        end
    end
    return router.setRouterConfig(self, opts)
end

function server:getRouterId(name)
    if not router.routerExist(self, name) then
        return nil
    end
    return router.getRouterInfo(self, name).id
end

-- returns a table with the ids of router and what channels they use.
-- this is used to send the router ids to the client.
function server:packRouter()
    local result = {}
    for k, v in pairs(self.dynamicRouters) do
        result[v.name] = {
            channel = v.channel,
            id = v.id
        }
    end
    return result
end

-- returns a table with the channels information.
function server:packChannel()
    local result = {}
    for k, v in pairs(self.mcha.indexToMcha) do
        result[k] = {
            serialize = v.serialize,
            flags = v.flags,
            name = v.name
        }
    end
    return result
end

function server:packStorage()
    local data = self.clientStorage.storage

    local result = {}

    print(inspect(data))
    for field, info in pairs(data) do
        local public = info.public
        if public then
            local _type = info.type
            local value = info.value
            local read_only = info.read_only or false
            local default_value = info.default_value or value
            result[field] = {
                name = field,
                type = _type,
                value = value,
                read_only = read_only,
                default_value = default_value
            }
        end
    end
    return result
end

function server:newClient(peer)
	if not self._opened then
		peer:disconnect_now(errorHandler.new("SERVICE_UNAVAILABLE").code)
		return nil
	end

    local conn = connection.new(peer)
    local ip, port, _ = conn:getIpPort()

    local client = {
        connection = conn,
        ping = conn:getPing(),
        state = conn:getState(),
        address = conn:getAddress(),
        ip = ip,
        port = port,
        storagePointer = 0
    }

    -- sets up the client local storage
    client.storage = storage.new(self.clientStorage.record)
    for key, opts in pairs(self.clientStorage.storage) do
        client.storage:store(key, opts.value, opts)
    end

    self.connectionCount = self.connectionCount + 1
    self.clientsByIndex[client.connection:index()] = client
    self.clientsById[client.connection:id()] = client

    return client
end

function server:getClientByIndex(index)
    return self.clientsByIndex[index]
end

function server:getClientByConnectionId(id)
    return self.clientsById[id]
end

-- internal use only
function server:_send(client, _id, data)
    local payloadInfo = router.getRouterInfo(self, _id)

	if not payloadInfo then

		return false, "no payload info"
	end

    local mcha = mchannel.getMcha(self, payloadInfo.channel)

    local rawdata, err = serialize.serialize(mcha, _id, data)
    if err then
        return false, err
    end

    client.connection:send(rawdata, mcha)
end

-- external use only
function server:send(client, _id, data)
    if _id < 4 then
        return false, "restricted router id " .. tostring(_id)
    end

    local sucess, result = self:_send(client, _id, data)

    return sucess, result
end

function server:update(dt)
    if not self.host then
        return
    end

    for k, client in pairs(self.clientsByIndex) do
        local conn = client.connection
        client.ping = conn:getPing()
        client.state = conn:getState()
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

function server:close(client, errx)
    errx = errx or errorHandler.new("SERVER")
    client._disconnectCode = errx.code
    client.connection:close(errx.code)
end

return _M
