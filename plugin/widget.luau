local COLORS = {
    blocked = "error",
    working = "primary",
    done = "tertiary",
    idle = "on_surface_variant",
    shells = "on_surface_variant",
    empty = "on_surface_variant",
    offline = "on_surface_variant",
    unknown = "on_surface_variant",
}

local GLYPHS = {
    blocked = "alert-triangle",
    working = "terminal-2",
    done = "circle-check",
    idle = "terminal-2",
    shells = "terminal-2",
    empty = "terminal-2",
    offline = "terminal-2",
    unknown = "terminal-2",
}

local function fallbackSnapshot()
    return {
        state = "unknown",
        running = false,
        counts = {
            blocked = 0,
            working = 0,
            done = 0,
            idle = 0,
            unknown = 0,
            agents = 0,
            shells = 0,
            total = 0,
        },
        agents = {},
        shells = {},
    }
end

local function barText(state, counts)
    if state == "blocked" then
        return noctalia.tr("bar_blocked", { count = tostring(counts.blocked or 0) })
    elseif state == "working" then
        return noctalia.tr("bar_working", { count = tostring(counts.working or 0) })
    elseif state == "done" then
        return noctalia.tr("bar_done", { count = tostring(counts.done or 0) })
    elseif state == "idle" then
        return noctalia.tr("bar_idle", { count = tostring(counts.idle or 0) })
    elseif state == "unknown" and (counts.unknown or 0) > 0 then
        return noctalia.tr("bar_agents_unknown", { count = tostring(counts.unknown) })
    elseif state == "shells" then
        return noctalia.tr("bar_shells", { count = tostring(counts.shells or 0) })
    elseif state == "empty" then
        return noctalia.tr("bar_empty")
    elseif state == "offline" then
        return noctalia.tr("bar_offline")
    end
    return noctalia.tr("bar_unknown")
end

local function render(value)
    local snapshot = type(value) == "table" and value or fallbackSnapshot()
    local state = COLORS[snapshot.state] and snapshot.state or "unknown"
    local counts = type(snapshot.counts) == "table" and snapshot.counts or fallbackSnapshot().counts
    local color = COLORS[state]
    local glyph = GLYPHS[state]

    barWidget.setGlyph(glyph)
    barWidget.setText(barText(state, counts))
    barWidget.setColor(color)
    barWidget.setGlyphColor(color)
    local statusKey = "detail_" .. state
    if state == "offline" then
        statusKey = "tooltip_offline"
    elseif state == "unknown" then
        statusKey = if snapshot.running then "detail_agents_unknown" else "tooltip_unknown"
    end
    local rows = {
        { noctalia.tr("tooltip_status"), noctalia.tr(statusKey) },
    }
    if type(counts.agents) == "number" then
        table.insert(rows, { noctalia.tr("tooltip_agents"), tostring(counts.agents) })
    end
    for _, kind in { "blocked", "working", "done", "idle", "unknown" } do
        if (counts[kind] or 0) > 0 then
            table.insert(rows, { noctalia.tr("item_" .. kind), tostring(counts[kind]) })
        end
    end
    table.insert(rows, { noctalia.tr("tooltip_shells"), tostring(counts.shells or 0) })
    table.insert(rows, { noctalia.tr("tooltip_action"), noctalia.tr("tooltip_click_hint") })
    barWidget.setTooltip(rows)
end

noctalia.state.watch("status", render)
render(noctalia.state.get("status"))

function onClick()
    noctalia.state.set("refresh", (noctalia.state.get("refresh") or 0) + 1)
    noctalia.togglePanel("kawaiilang/herdr-status:panel")
end
