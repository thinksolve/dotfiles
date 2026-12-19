local M = {}

local termIDs = {
	["com.github.wez.wezterm"] = true,
	["com.mitchellh.ghostty"] = true,
	["com.googlecode.iterm2"] = true,
	["com.apple.Terminal"] = true,
	["net.kovidgoyal.kitty"] = true,
}

local hotkeys = {}

local function isTerminal(app)
	app = app or hs.application.frontmostApplication()
	return app ~= nil and termIDs[app:bundleID()] == true
end

local function setEnabled(hk, enable)
	hk[enable and "enable" or "disable"](hk)
end

-- keep a reference on the module so it can't be garbage collected (claude suggested)
M.watcher = hs.application.watcher
	.new(function(_, event, app)
		if event == hs.application.watcher.activated then
			local enabled = not isTerminal(app)
			for _, hk in ipairs(hotkeys) do
				setEnabled(hk, enabled)
			end
		end
	end)
	:start()

function M.bind(mods, key, callback)
	local hk = hs.hotkey.new(mods, key, callback)
	setEnabled(hk, not isTerminal())
	table.insert(hotkeys, hk)
	return hk
end

return M
