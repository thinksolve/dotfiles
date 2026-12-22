local M = {}

local snippetsPath = os.getenv("HOME")
	.. "/Library/Application Support/Alfred/Alfred.alfredpreferences/snippets/Default Collection"

-- Actions -------------------------------------------------------------
local function urlSearch(template, opts)
	opts = opts or {}
	return function(arg)
		local url = template:format(hs.http.encodeForQuery(arg))
		local args

		if opts.incognito or opts.newWindow then
			args = { "-a", "Brave Browser", "-n", "--args" }
			if opts.incognito then
				table.insert(args, "--incognito")
			end
			if opts.newWindow then
				table.insert(args, "--new-window")
			end
			table.insert(args, url)
		else
			args = { "-a", "Brave Browser", url }
		end

		hs.task.new("/usr/bin/open", nil, args):start()
	end
end

local actions = {
	b = {
		title = "DuckDuckGo (Brave, incognito)",
		run = urlSearch("https://duckduckgo.com/?q=%s", { incognito = true, newWindow = true }),
	},
	gh = {
		title = "GitHub search",
		run = urlSearch("https://github.com/search?q=%s", { newWindow = true }),
	},
	yt = {
		title = "YouTube search",
		run = urlSearch("https://www.youtube.com/results?search_query=%s"), -- default: new tab
	},
}

-- Snippets ------------------------------------------------------------

local function loadSnippets()
	local snippets = {}

	local iter, dirObj = hs.fs.dir(snippetsPath)
	if not iter then
		print("Snippets folder not found:", snippetsPath)
		return snippets
	end

	for file in iter, dirObj do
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

-- this doesnt sort how i want ..
local function snippetChoices(snippets, query)
	query = query:lower()

	local choices = {}

	for _, snippet in ipairs(snippets) do
		local searchable = table
			.concat({
				snippet.name or "",
				snippet.keyword or "",
				-- snippet.content or "", -- NOTE: dec-19-2026: why was this even here?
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

-- Chooser -------------------------------------------------------------

function M.show()
	local snippets = loadSnippets()

	local chooser = hs.chooser.new(function(choice)
		if not choice then
			return
		end

		-- action row: run the workflow
		if choice.action then
			actions[choice.action].run(choice.arg)
			return
		end

		-- snippet row: paste it
		hs.pasteboard.setContents(choice.content)
		hs.eventtap.keyStroke({ "cmd" }, "v")
	end)

	local function makeChoices(query)
		-- action mode: "<keyword> <argument>"
		local keyword, arg = query:match("^(%S+)%s+(.+)$")
		local action = keyword and actions[keyword]
		if action then
			return {
				{ text = action.title, subText = arg, action = keyword, arg = arg },
			}
		end

		-- snippet mode
		return snippetChoices(snippets, query)
	end

	chooser:choices(makeChoices(""))
	chooser:queryChangedCallback(function(query)
		chooser:choices(makeChoices(query))
	end)

	chooser:placeholderText("Search snippets or type: b <search>")
	chooser:width(40)
	chooser:rows(10)
	chooser:show()
end

return M
