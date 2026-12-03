
-- by: MB 2025
--[[
channel

id
serialize -- if false then can only accept numbers or string

]] local _M = {}

local default_channel_config = {
    serialize = true,
    flags = "reliable"
}

-- sets up the configuration of the channels.
-- server side: done in the start of the script.
-- client side: server give on the first message the configuration of the channels.

function _M.setChannels(soc, opts) -- soc(server or client)
    opts = opts or {}
    local mchas = {} -- index to mcha
    local nameToMcha = {} -- name to index
    for i = 0, soc.channel_count - 1 do
        -- fills the mcha if empty
        local conf = opts[i] or default_channel_config
        local c = {}
        for k, v in pairs(conf) do
            c[k] = v
        end

        c.name = c.name or "channel " .. i
        c._channel = i

        -- check if name is repeated
        if nameToMcha[c.name] then
            return nil, "duplicated channel name " .. tostring(c.name)
        end

        nameToMcha[c.name] = i
        mchas[i] = c
    end

    soc.mcha.nameToIndex = nameToMcha
    soc.mcha.indexToMcha = mchas

    return true, nil
end

function _M.getMcha(soc, i_name)
	if type(i_name) == "string" then
		local index = soc.mcha.nameToIndex[i_name]
		if not index then
			return nil
		end
    	return soc.mcha.indexToMcha[index]
	end

	if type(i_name) == "number" then
		return soc.mcha.indexToMcha[i_name]
	end

	return nil
end

function _M.channelExist(soc, i_name)
	return _M.getMcha(soc, i_name) ~= nil
end

return _M
