local mecra = require("mecra")

local CUT_LEVEL = -1

local LOG, WARNING, ERROR = mecra.errorLevels.log, mecra.errorLevels.warning, mecra.errorLevels.error

local _M = {}

local types = {
    SUCCESS = {0, LOG},

    RECEIVE_IN_CHANNEL_NOT_REGISTRED = {100, WARNING}, -- connection send a package in a channel that is not registred
    RECEIVE_IN_ID_NOT_REGISTRED = {101, WARNING}, -- connection send a package in a router that is not registred

    -- DICONNECT
    BAD_REQUEST = {500, ERROR}, -- ltab flags the package as 'garbage'
    UNAUTHORIZED = {501, ERROR}, -- ip banned
    CONTENT_TOO_LARGE = {502, ERROR}, -- ltab flags the package as 'too large'
    TOO_MANY_REQUEST = {503, ERROR}, -- too many connection request
    INVALID_HANDSHAKE = {504, ERROR}, -- handshake has unknown or garbage data

    INTERNAL_SERVER_ERROR = {510, ERROR}, -- server encountered an undocumented error
    SERVICE_UNAVAILABLE = {511, ERROR}, -- server has the ready flag set to 'false'

    HOST_OK = {520, LOG}, -- both side agree with the disconnect
    HOST_FAIL = {521, LOG}, -- one side disconnect early for unknow reason
    CLIENT = {530, LOG}, -- client wants to disconnect,
    SERVER = {540, LOG} -- server wants to disconnect,
}

local callbacks = {}

function _M.call(name)
    if not callbacks[name] then
        return false
    end
    local t = callbacks[name]
    for i, info in ipairs(t) do
        if info.level >= CUT_LEVEL then
            if t.callback then
                t.callback(name, info.code, info.level)
            end
        end
    end
end

function _M.on(name, call)
    if not callbacks[name] then
        callbacks[name] = {}
    end

    local err = types[name]

    if not err then
        return false
    end

    local t = callbacks[name]
    t[#t + 1] = {
        level = err.level,
        code = err.code,
        name = err.name,
        callback = call
    }

    return true
end

local errx = {}
errx.__index = errx

function _M.new(name)
    if not types[name] then
        return nil
    end

    local self = setmetatable({}, errx)

    local err = types[name]

    self.name = name
    self.code = err[1]
    self.level = err[2]

    _M.call(self.name)

    return self
end

function _M.get(code)
    for k, v in pairs(types) do
        if v[1] == code then
            return k, v
        end
    end
    return nil, nil
end

return _M
