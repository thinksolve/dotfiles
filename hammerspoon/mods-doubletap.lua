local M = {}

local MODIFIERS = { cmd = true, shift = true, alt = true, ctrl = true, fn = true }

-- keys: a key name ("cmd", "rightcmd", ...) or a list of names for the same
--       modifier, e.g. { "cmd", "rightcmd" } to accept either side
function M.bind(keys, callback, opts)
	opts = opts or {}
	local threshold = opts.threshold or 0.35 -- time between keyups
	local maxHold = opts.maxHold or 2 -- fails if either keydown->keyup time exceeds this value

	if type(keys) == "string" then
		keys = { keys }
	end

	local valid, modifier = {}, nil
	for _, name in ipairs(keys) do
		local code = hs.keycodes.map[name]
		assert(code, "unknown key: " .. name)
		local mod = name:gsub("^right", "")
		assert(MODIFIERS[mod], name .. " is not a modifier key")
		assert(modifier == nil or modifier == mod, "all keys must be the same modifier")
		modifier = mod
		valid[code] = true
	end

	local lastTap, pressedAt = 0, nil
	local types = hs.eventtap.event.types

	local function reset()
		lastTap, pressedAt = 0, nil
	end

	local tap = hs.eventtap.new({ types.flagsChanged, types.keyDown }, function(event)
		-- a real keypress (e.g. Cmd+C) cancels the sequence
		if event:getType() == types.keyDown then
			reset()
			return false
		end

		-- a different modifier (or the other side, if not accepted) cancels it
		if not valid[event:getKeyCode()] then
			reset()
			return false
		end

		local flags = event:getFlags()

		if flags[modifier] then
			-- press: only counts if it's the sole modifier held
			local count = 0
			for _ in pairs(flags) do
				count = count + 1
			end
			pressedAt = (count == 1) and hs.timer.secondsSinceEpoch() or nil
			return false
		end

		-- release
		local now = hs.timer.secondsSinceEpoch()
		local wasQuickTap = pressedAt and (now - pressedAt) <= maxHold
		pressedAt = nil

		if not wasQuickTap then
			lastTap = 0
		elseif now - lastTap < threshold then
			lastTap = 0
			hs.timer.doAfter(0, callback)
		else
			lastTap = now
		end

		return false
	end)

	tap:start()
	return tap
end

return M
