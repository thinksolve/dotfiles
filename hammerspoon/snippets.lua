local M = {}

-- local snippetsPath = hs.fs.pathToAbsolute("~/.dotfiles/hammerspoon/snippets.json")
--
-- local function loadSnippets()
-- 	local data = hs.json.read(snippetsPath)
--
-- 	assert(data and data.snippets, "Failed to load snippets.json")
--
-- 	return data.snippets
-- end
--
local snippetsPath = os.getenv("HOME")
	.. "/Library/Application Support/Alfred/Alfred.alfredpreferences/snippets/Default Collection"
local function loadSnippets()
	local snippets = {}

	for file in hs.fs.dir(snippetsPath) do
		if file:match("%.json$") then
			local path = snippetsPath .. "/" .. file
			local data = hs.json.read(path)

			local snippet = data and data.alfredsnippet

			if snippet then
				table.insert(snippets, {
					name = snippet.name,
					keyword = snippet.keyword,
					content = snippet.snippet,
					uid = snippet.uid,
				})
			end
		end
	end

	print("Loaded snippets:", #snippets)

	return snippets
end

-- local function showSnippets()
function M.show()
	local snippets = loadSnippets()

	local chooser = hs.chooser.new(function(choice)
		if not choice then
			return
		end

		hs.pasteboard.setContents(choice.content)
		hs.eventtap.keyStroke({ "cmd" }, "v")
	end)

	-- local function makeChoices(query)
	-- 	query = query:lower()
	--
	-- 	local choices = {}
	--
	-- 	for _, snippet in ipairs(snippets) do
	-- 		local searchable = table
	-- 			.concat({
	-- 				snippet.name or "",
	-- 				snippet.category or "",
	-- 				table.concat(snippet.keywords or {}, " "),
	-- 			}, " ")
	-- 			:lower()
	--
	-- 		if query == "" or searchable:find(query, 1, true) then
	-- 			table.insert(choices, {
	-- 				text = snippet.name,
	-- 				subText = snippet.category,
	-- 				content = snippet.content,
	-- 			})
	-- 		end
	-- 	end
	--
	-- 	return choices
	-- end

	local function makeChoices(query)
		query = query:lower()

		local choices = {}

		for _, snippet in ipairs(snippets) do
			local searchable = table
				.concat({
					snippet.name or "",
					snippet.keyword or "",
					snippet.content or "",
				}, " ")
				:lower()

			if query == "" or searchable:find(query, 1, true) then
				table.insert(choices, {
					text = snippet.name or snippet.keyword or "Untitled",
					subText = snippet.keyword or "",
					content = snippet.content,
				})
			end
		end

		return choices
	end
	chooser:choices(makeChoices(""))
	chooser:queryChangedCallback(function(query)
		chooser:choices(makeChoices(query))
	end)

	chooser:placeholderText("Search snippets...")
	chooser:width(40)
	chooser:rows(10)
	chooser:show()
end

-- hs.hotkey.bind({ "ctrl", "option" }, "s", showSnippets)
return M
