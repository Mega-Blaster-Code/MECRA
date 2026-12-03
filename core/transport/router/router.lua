-- ROUTER
-- router.lua
-- by: MB 2026
local _M = {}

_G.package.loaded[...] = _M

local mecra = require("mecra")

local path = mecra._cur_path

local defaults = {"handshake", "storage"}

local defaultRouterTypes = {}

for i, name in ipairs(defaults) do
    defaultRouterTypes[name] = {
        callback = require(path .. ".actions." .. name),
        name = name,
        id = i - 1
    }
end

local function f(soc, from, data)
    print("CALLBACK NOT SET", inspect(data))
end

function _M.register(soc, id, name, channel, callback, dynamic)
    dynamic = dynamic or soc.dynamicRouters
    dynamic[id] = {
        name = name,
        callback = callback,
        channel = 0,
        id = id
    }
    return dynamic
end

function _M.setRouterConfig(soc, opts)
    opts = opts or {}

    local defaults = defaultRouterTypes
    local dynamicRouters = {}
    local defaultConfig = soc.defaultConfig or {}

    for name, config in pairs(defaults) do
        dynamicRouters[config.id] = {
            name = name,
            callback = config.callback,
            channel = 0,
            id = config.id
        }
    end

    local names = {}

    for name in pairs(opts) do
        if defaults[name] then
            return false, "Invalid router name: " .. name
        end

        names[#names + 1] = name
    end

    table.sort(names)

    local nextType = 8

    for _, name in ipairs(names) do
        local info = opts[name]
        local payloadConfig = defaultConfig[name] or {}

        local payloadType = info.id or nextType

        if not info.id then
            nextType = nextType + 1
        end

        dynamicRouters[payloadType] = {
            name = name,
            callback = info.callback or payloadConfig.callback or f,
            channel = info.channel or 0,
            id = payloadType
        }
    end

    soc.dynamicRouters = dynamicRouters

    return true
end

function _M.getRouterInfo(soc, _id_name)
    if type(_id_name) == "string" then -- name
        for _id, info in pairs(soc.dynamicRouters) do
            if info.name == _id_name then
                return info
            end
        end
        return nil
    end

    if type(_id_name) == "number" then -- id
        local pay = soc.dynamicRouters[_id_name]
        return pay
    end

    return nil
end

function _M.routerExist(soc, _id_name)
    local info = _M.getRouterInfo(soc, _id_name)
    return info ~= nil
end

function _M.dispatch(soc, _id, ...)
    local payloadInfo = _M.getRouterInfo(soc, _id)
    if not payloadInfo then
        return false, "router"
    end
    return payloadInfo.callback(soc, ...)
end

return _M
