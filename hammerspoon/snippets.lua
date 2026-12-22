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
local function getSnippets()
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

local getSnippetsCached = (function()
	local cache, cacheStamp

	-- this fn could be moved out ...
	local function dirStamp()
		local newest, count = 0, 0
		local iter, dirObj = hs.fs.dir(snippetsPath)
		if not iter then
			return "missing"
		end

		for file in iter, dirObj do
			if file:match("%.json$") then
				local attrs = hs.fs.attributes(snippetsPath .. "/" .. file)
				if attrs and attrs.modification > newest then
					newest = attrs.modification
				end
				count = count + 1
			end
		end

		return newest .. ":" .. count -- count catches deletions
	end

	return function()
		local stamp = dirStamp()

		if cache and stamp == cacheStamp then
			return cache
		end
		hs.alert.show("snippets loaded without cache")

		cache = getSnippets()
		cacheStamp = stamp
		return cache
	end
end)()

local function wordStartFind(s, q)
	-- treat any non-alphanumeric as a word separator, then look for q at a word start
	local normalized = " " .. (s:gsub("[^%w]", " "))
	return normalized:find(" " .. q, 1, true) ~= nil
end

local function score(snippet, query)
	local kw = (snippet.keyword or ""):lower()
	local name = (snippet.name or ""):lower()

	if query == "" then
		return 0
	end

	if kw == query then
		return 100
	end -- exact keyword
	if kw:sub(1, #query) == query then
		return 90
	end -- keyword prefix
	if name:sub(1, #query) == query then
		return 80
	end -- name prefix
	if wordStartFind(kw, query) then
		return 70
	end -- keyword word-start
	if wordStartFind(name, query) then
		return 60
	end -- name word-start
	if kw:find(query, 1, true) then
		return 40
	end -- keyword substring
	if name:find(query, 1, true) then
		return 30
	end -- name substring

	return nil -- no match
end

local function snippetChoices(snippets, query)
	query = query:lower()

	local scored = {}

	for _, snippet in ipairs(snippets) do
		local s = score(snippet, query)
		if s then
			table.insert(scored, {
				score = s,
				sortKey = (snippet.keyword or snippet.name or ""):lower(),
				choice = {
					text = snippet.name or snippet.keyword or "Untitled",
					subText = snippet.keyword or "",
					content = snippet.content,
					uid = snippet.uid,
				},
			})
		end
	end

	table.sort(scored, function(a, b)
		if a.score ~= b.score then
			return a.score > b.score
		end
		return a.sortKey < b.sortKey
	end)

	local choices = {}
	-- for _, item in ipairs(scored) do
	-- 	table.insert(choices, item.choice)
	--
	-- capping list, since this runs per keystroke .. i dont scroll the chooser anyway
	for i = 1, math.min(#scored, 15) do
		choices[i] = scored[i].choice
	end
	return choices
end

-- Chooser -------------------------------------------------------------

function M.show()
	local snippets = getSnippetsCached()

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
		hs.eventtap.keyStroke({ "cmd" }, "v", 1000)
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
