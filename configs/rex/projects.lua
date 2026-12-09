-- Open a project as a session: pick a folder under ~/Projects/{p,w}, here
-- or on a host reached over ssh, and show a session named after it that
-- starts in that folder. An existing session with that name is reused.

local ROOTS = { "w", "p" }

local function lines(text)
	local out = {}
	for line in (text or ""):gmatch("[^\n]+") do
		out[#out + 1] = line
	end
	return out
end

-- The find command, with roots given relative to the home directory on
-- whichever machine runs it.
local function find_argv(home)
	local argv = { "find" }
	for _, root in ipairs(ROOTS) do
		argv[#argv + 1] = home .. "/Projects/" .. root
	end
	for _, word in ipairs({ "-mindepth", "1", "-maxdepth", "1", "-type", "d" }) do
		argv[#argv + 1] = word
	end
	return argv
end

local function local_projects()
	local r = rex.exec(find_argv(os.getenv("HOME")), { timeout = 5 })
	return lines(r and r.stdout)
end

-- Hosts reached over ssh, as { label = ..., endpoint = "ssh://user@host" }.
local function ssh_hosts()
	local out = {}
	local r = rex.call("hosts.list")
	for _, host in ipairs(r and r.hosts or {}) do
		for _, endpoint in ipairs(host.endpoints or {}) do
			if endpoint:match("^ssh://") then
				out[#out + 1] = { label = host.label, endpoint = endpoint }
				break
			end
		end
	end
	return out
end

local function remote_projects(host)
	-- The remote shell expands ~, so the roots need no home directory here.
	local command = table.concat(find_argv("~"), " ") .. " 2>/dev/null"
	local r = rex.exec(
		{ "ssh", "-n", "-o", "BatchMode=yes", "-o", "ConnectTimeout=5", host.endpoint, command },
		{ timeout = 10 }
	)
	return lines(r and r.stdout)
end

local function pick()
	local items = {}
	for _, dir in ipairs(local_projects()) do
		items[#items + 1] = { id = dir, title = dir:match("[^/]+$"), subtitle = dir, icon = "folder" }
	end
	for _, host in ipairs(ssh_hosts()) do
		for _, dir in ipairs(remote_projects(host)) do
			items[#items + 1] = {
				id = host.label .. ":" .. dir,
				title = dir:match("[^/]+$"),
				subtitle = host.label .. ":" .. dir,
				icon = "server",
			}
		end
	end
	return rex.ui.pick({ title = "Open Project", placeholder = "Project", items = items })
end

rex.action({
	name = "project_open",
	title = "Open Project…",
	description = "Open a session for a project folder, here or on a host",
	args = { target = "string?" },
	run = function(ctx, args)
		-- target is /path or host:/path. Without one, ask.
		local target = args.target
		if not target then
			local why
			target, why = pick()
			if not target then
				return { cancelled = why }
			end
		end

		local label, dir = target:match("^([^/:]+):(/.*)$")
		local server = label and rex.server(label) or rex
		dir = dir or target
		local name = dir:match("[^/]+$"):gsub("%.", "_")

		-- Rex allows two sessions with one label, so look for one first.
		local session_id
		local list, err = server.call("session.list")
		if not list then
			error("cannot list sessions" .. (label and (" on " .. label) or "") .. ": " .. tostring(err))
		end
		for _, session in ipairs(list.sessions or {}) do
			if session.label == name then
				session_id = session.session_id
				break
			end
		end

		if not session_id then
			local created, create_err = server.call("session.create", {
				label = name,
				initial_windows = {
					{
						layout = rex.layout.block({
							flavor = "com.superlogical.terminal.shell",
							options = { cwd = dir },
						}),
					},
				},
			})
			if not created then
				error("cannot create " .. name .. ": " .. tostring(create_err))
			end
			session_id = created.session_id
		end

		-- Show the session, when a person asked for it with a key or the palette.
		-- From the command line the app refuses unless Remote Control is on in its
		-- settings, so there the session is only created.
		local interactive = ctx.origin == "key" or ctx.origin == "palette"
		local shown = false
		if interactive and not label then
			rex.client.queue("session.select", { session_id = session_id })
			shown = true
		elseif interactive then
			-- The app looks a session up on the server it is asked through, so a
			-- session on a host is requested through that host's server, of which
			-- the app is a client too.
			local why = "the app is not connected to " .. label
			local clients = server.call("client.list")
			for _, client in ipairs(clients and clients.clients or {}) do
				if client.info and client.info.kind == "app" and client.connection_state == "connected" then
					shown, why = server.call("client.perform", {
						client_id = client.client_id,
						action = "session.select",
						args = { session_id = session_id },
					})
					break
				end
			end
			if not shown then
				error(name .. " is ready on " .. label .. ", but Rex could not show it: " .. tostring(why))
			end
			shown = true
		end
		return { session_id = session_id, label = name, host = label, shown = shown }
	end,
})
