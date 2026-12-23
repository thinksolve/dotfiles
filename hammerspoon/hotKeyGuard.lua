return function(appIDs)
	local M = {}
	local hotkeys = {}

	local appIDSet = {}
	for _, id in ipairs(appIDs or {}) do
		appIDSet[id] = true
	end

	local function isExcluded(app)
		return app ~= nil and appIDSet[app:bundleID()] == true
	end

	local function setEnabled(hk, enabled)
		hk[enabled and "enable" or "disable"](hk)
	end

	M.watcher = hs.application.watcher
		.new(function(_, event, activatedApp)
			if event ~= hs.application.watcher.activated then
				return
			end

			local enabled = not isExcluded(activatedApp)

			for _, hk in ipairs(hotkeys) do
				setEnabled(hk, enabled)
			end
		end)
		:start()

	function M.bind(mods, key, ...)
		local hk = hs.hotkey.new(mods, key, ...)

		setEnabled(hk, not isExcluded(hs.application.frontmostApplication()))
		table.insert(hotkeys, hk)

		return hk
	end

	return M
end
