assert(displayed.visible == true, "initial unknown state must stay visible")
assert(displayed.text == "bar_unknown", "initial load before service must show unknown")
assert(#displayed.tooltip == 1 and displayed.tooltip[1][1] == "panel_title" and displayed.tooltip[1][2] == "tooltip_unknown")

noctalia.state.set("status", {
    state = "blocked",
    running = true,
    counts = { blocked = 2, working = 1, done = 0, idle = 0, unknown = 0, agents = 3, shells = 1, total = 4 },
    agents = {},
    shells = {},
})
assert(displayed.visible == true)
assert(displayed.text == "bar_blocked:2")
assert(displayed.glyph == "alert-triangle")
assert(displayed.color == "error" and displayed.glyphColor == "error")
assert(#displayed.tooltip == 3)
assert(displayed.tooltip[1][1] == "panel_title" and displayed.tooltip[1][2] == "count_blocked:2")
assert(displayed.tooltip[2][1] == "" and displayed.tooltip[2][2] == "count_working:1")
assert(displayed.tooltip[3][1] == "" and displayed.tooltip[3][2] == "count_shells:1")

noctalia.state.set("status", {
    state = "working",
    running = true,
    counts = { blocked = 0, working = 3, done = 0, idle = 0, unknown = 0, agents = 3, shells = 0, total = 3 },
    agents = {},
    shells = {},
})
assert(displayed.visible == true)
assert(displayed.text == "bar_working:3")
assert(displayed.glyph == "terminal-2")
assert(displayed.color == "primary")
assert(#displayed.tooltip == 1 and displayed.tooltip[1][2] == "count_working:3", "zero-count rows must be omitted")

noctalia.state.set("status", {
    state = "done",
    running = true,
    counts = { blocked = 0, working = 0, done = 1, idle = 0, unknown = 0, agents = 1, shells = 0, total = 1 },
    agents = {},
    shells = {},
})
assert(displayed.visible == true)
assert(displayed.text == "bar_done:1")
assert(displayed.glyph == "circle-check")
assert(displayed.color == "tertiary")

noctalia.state.set("status", {
    state = "shells",
    running = true,
    counts = { blocked = 0, working = 0, done = 0, idle = 0, unknown = 0, agents = 0, shells = 2, total = 2 },
    agents = {},
    shells = {},
})
assert(displayed.visible == true)
assert(displayed.text == "", "shells-only bar state must render glyph only")
assert(displayed.glyph == "terminal-2")
assert(#displayed.tooltip == 1 and displayed.tooltip[1][2] == "count_shells:2")

noctalia.state.set("status", {
    state = "empty",
    running = true,
    counts = { blocked = 0, working = 0, done = 0, idle = 0, unknown = 0, agents = 0, shells = 0, total = 0 },
    agents = {},
    shells = {},
})
assert(displayed.visible == true)
assert(displayed.text == "", "empty bar state must render glyph only")
assert(#displayed.tooltip == 1 and displayed.tooltip[1][2] == "detail_empty")

noctalia.state.set("status", {
    state = "offline",
    running = false,
    counts = { blocked = 0, working = 0, done = 0, idle = 0, unknown = 0, agents = 0, shells = 0, total = 0 },
    agents = {},
    shells = {},
})
assert(displayed.visible == false, "offline state must hide the bar widget")
assert(displayed.text == "")
assert(#displayed.tooltip == 1 and displayed.tooltip[1][2] == "tooltip_offline")
assert(displayed.color == "on_surface_variant")

noctalia.state.set("status", { state = "unknown", running = true, counts = { unknown = 2 } })
assert(displayed.visible == true, "returning online must restore widget visibility")
assert(displayed.text == "bar_agents_unknown:2")
assert(#displayed.tooltip == 1 and displayed.tooltip[1][2] == "count_unknown:2")

noctalia.state.set("status", { state = "idle", running = true, counts = { idle = 1, unknown = 2, agents = 3 } })
assert(displayed.text == "bar_idle:1")
assert(displayed.glyph == "terminal-2")
assert(#displayed.tooltip == 2)
assert(displayed.tooltip[1][2] == "count_idle:1")
assert(displayed.tooltip[2][2] == "count_unknown:2")

onClick()
assert(values.refresh == 1, "click must request refresh")
assert(#toggledPanels == 1 and toggledPanels[1] == "kawaiilang/herdr-status:panel", "click must toggle panel")
assert(#calls == 0 and interval == nil, "bar widget must not poll directly")
print("Herdr status widget fixtures passed")
