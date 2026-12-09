-- Rex config, migrated from tmux (~/.config/tmux/tmux.conf). Prefix: ctrl+a.

-- cmd+k belongs to paneru (cmd+h/j/k/l), so the session picker lives under
-- the prefix instead. (Rex's keymap has nothing on cmd+k to unbind.)
rex.bind("ctrl+a>s", "session.switch")

-- Send the prefix key through to the application
rex.bind("ctrl+a>ctrl+a", "pane.send_key", { key = "ctrl+a" })

-- Pane focus
rex.bind("ctrl+a>h", "pane.focus", { direction = "left" })
rex.bind("ctrl+a>j", "pane.focus", { direction = "down" })
rex.bind("ctrl+a>k", "pane.focus", { direction = "up" })
rex.bind("ctrl+a>l", "pane.focus", { direction = "right" })

-- Pane resize
rex.bind("ctrl+a>shift+h", "pane.resize", { amount = 5, direction = "left" })
rex.bind("ctrl+a>shift+j", "pane.resize", { amount = 5, direction = "down" })
rex.bind("ctrl+a>shift+k", "pane.resize", { amount = 5, direction = "up" })
rex.bind("ctrl+a>shift+l", "pane.resize", { amount = 5, direction = "right" })

-- Repeat mode (tmux `bind -r`): ctrl+a then r enters, enter or escape leaves
rex.mode("repeat", { exclusive = true })
rex.bind("ctrl+a>r", "client.mode.enter", { name = "repeat" })
rex.bind("repeat/enter", "client.mode.exit")
rex.bind("repeat/escape", "client.mode.exit")
rex.bind("repeat/shift+h", "pane.resize", { amount = 5, direction = "left" })
rex.bind("repeat/shift+j", "pane.resize", { amount = 5, direction = "down" })
rex.bind("repeat/shift+k", "pane.resize", { amount = 5, direction = "up" })
rex.bind("repeat/shift+l", "pane.resize", { amount = 5, direction = "right" })

-- Tabs (tmux windows)
rex.bind("ctrl+a>c", "client.tab.new")
rex.bind("ctrl+a>n", "client.tab.next")
rex.bind("ctrl+a>p", "client.tab.previous")
rex.bind("ctrl+a>,", "client.tab.rename")
for index = 1, 9 do
  rex.bind("ctrl+a>" .. index, "client.tab.goto", { index = index })
end

-- Splits and closing
rex.bind("ctrl+a>shift+5", "pane.split.right") -- %
rex.bind("ctrl+a>-", "pane.split.down")
rex.bind("ctrl+a>x", "pane.close")
rex.bind("ctrl+a>shift+x", "session.close")

-- Project picker (projects.lua): open a session for a project folder, here or
-- on a host. Also in the command palette as "Open Project…".
require("projects")
rex.bind("ctrl+a>g", "project_open")
