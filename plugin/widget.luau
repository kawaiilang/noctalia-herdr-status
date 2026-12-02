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

local TOOLTIP_KINDS = {
    "blocked",
    "working",
    "done",
    "idle",
    "unknown",
    "shells",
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
    elseif state == "shells" or state == "empty" or state == "offline" then
        return ""
    end
    return noctalia.tr("bar_unknown")
end

local function buildTooltip(snapshot, state, counts)
    local title = noctalia.tr("panel_title")
    if snapshot.running ~= true then
        local statusKey = if state == "offline" then "tooltip_offline" else "tooltip_unknown"
        return {
            { title, noctalia.tr(statusKey) },
        }
    end

    local rows = {}
    for _, kind in ipairs(TOOLTIP_KINDS) do
        local count = counts[kind] or 0
        if count > 0 then
            local left = if #rows == 0 then title else ""
            table.insert(rows, { left, noctalia.tr("count_" .. kind, { count = tostring(count) }) })
        end
    end

    if #rows == 0 then
        local fallbackKey = if state == "unknown" then "detail_agents_unknown" else "detail_empty"
        table.insert(rows, { title, noctalia.tr(fallbackKey) })
    end
    return rows
end

local function render(value)
    local snapshot = type(value) == "table" and value or fallbackSnapshot()
    local state = COLORS[snapshot.state] and snapshot.state or "unknown"
    local counts = type(snapshot.counts) == "table" and snapshot.counts or fallbackSnapshot().counts
    local color = COLORS[state]
    local glyph = GLYPHS[state]

    barWidget.setVisible(state ~= "offline")
    barWidget.setGlyph(glyph)
    barWidget.setText(barText(state, counts))
    barWidget.setColor(color)
    barWidget.setGlyphColor(color)
    barWidget.setTooltip(buildTooltip(snapshot, state, counts))
end

noctalia.state.watch("status", render)
render(noctalia.state.get("status"))

function onClick()
    noctalia.state.set("refresh", (noctalia.state.get("refresh") or 0) + 1)
    noctalia.togglePanel("kawaiilang/herdr-status:panel")
end
