-- Open a project as a session: pick a folder under ~/Projects/{w,p}, here or
-- on a host reached over ssh, and show a session named after it that starts in
-- that folder. An existing session with that name is reused.
--
-- Two facts about Rex shape this file. Inside an action, rex.call goes to the
-- server that owns the focused session, which is a host's server when a pane
-- on that host is focused. And the app looks a session up on the server it is
-- asked through.

-- A shell command, so that ~ is the home directory of whichever machine runs it.
local FIND = "find ~/Projects/w ~/Projects/p -mindepth 1 -maxdepth 1 -type d 2>/dev/null"
-- The server that runs this file has a bare PATH, so name the command in full.
-- Should eventually be replaced but since the client is only running on macOS right now it should be fine
local REX = "/opt/homebrew/bin/rex"

local function lines(result)
	local out = {}
	for line in (result and result.stdout or ""):gmatch("[^\n]+") do
		out[#out + 1] = line
	end
	return out
end

-- This machine's own server, whatever is focused: the command always reaches it.
local here = {}
function here.call(method, params)
	local r, err = rex.exec({ REX, "api", "call", method, rex.json.encode(params or {}) }, { timeout = 10 })
	if not (r and r.ok) then
		return nil, r and r.stderr or err
	end
	return rex.json.decode(r.stdout)
end

-- Every project as a picker item, whose id is /path or host:/path.
local function projects()
	local items = {}
	local function add(prefix, dirs, icon)
		for _, dir in ipairs(dirs) do
			local id = prefix .. dir
			items[#items + 1] = { id = id, title = dir:match("[^/]+$"), subtitle = id, icon = icon }
		end
	end

	add("", lines(rex.exec({ "sh", "-c", FIND }, { timeout = 5 })), "folder")
	local hosts = here.call("hosts.list")
	for _, host in ipairs(hosts and hosts.hosts or {}) do
		local endpoint = host.endpoints[1] or ""
		if endpoint:match("^ssh://") then
			local ssh = { "ssh", "-n", "-o", "BatchMode=yes", "-o", "ConnectTimeout=5", endpoint, FIND }
			add(host.label .. ":", lines(rex.exec(ssh, { timeout = 10 })), "server")
		end
	end
	return items
end

-- The session called name on server, created in dir if there is none yet.
-- Rex allows two sessions with one label, so look before creating.
local function session_for(server, name, dir)
	local list = assert(server.call("session.list"))
	for _, session in ipairs(list.sessions or {}) do
		if session.label == name then
			return session.session_id
		end
	end
	local shell = rex.layout.block({ flavor = "com.superlogical.terminal.shell", options = { cwd = dir } })
	return assert(server.call("session.create", { label = name, initial_windows = { { layout = shell } } })).session_id
end

-- Make the app show a session. host is nil for one on this machine.
local function show(ctx, server, host, session_id)
	local select = { action = "session.select", args = { session_id = session_id } }
	if not host and not ctx.server then
		rex.client.queue(select.action, select.args)
	elseif not host then
		-- Focused on a host: ask through this machine's server, which runs this file.
		assert(rex.client.perform(select))
	else
		-- Ask through the host's server, of which the app is a client too.
		local clients = assert(server.call("client.list"))
		for _, client in ipairs(clients.clients or {}) do
			if client.info and client.info.kind == "app" and client.connection_state == "connected" then
				select.client_id = client.client_id
				return assert(server.call("client.perform", select))
			end
		end
		error("the app is not connected to " .. host)
	end
end

rex.action({
	name = "project_open",
	title = "Open Project…",
	description = "Open a session for a project folder, here or on a host",
	args = { target = "string?" },
	run = function(ctx, args)
		local target = args.target
			or rex.ui.pick({ title = "Open Project", placeholder = "Project", items = projects() })
		if not target then
			return
		end
		local host, dir = target:match("^([^/:]+):(/.*)$")
		dir = dir or target

		local server
		if not host then
			server = ctx.server and here or rex
		elseif host == ctx.server then
			server = rex
		else
			server = rex.server(host)
		end

		local session_id = session_for(server, dir:match("[^/]+$"):gsub("%.", "_"), dir)
		-- From the command line the app refuses to switch unless Remote Control
		-- is on, so there the session is only created.
		if ctx.origin == "key" or ctx.origin == "palette" then
			show(ctx, server, host, session_id)
		end
		return { session_id = session_id }
	end,
})
