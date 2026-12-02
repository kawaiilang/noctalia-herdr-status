--!nonstrict
local STATUS_COLORS = {
    blocked = "error",
    working = "primary",
    done = "tertiary",
    idle = "secondary",
    unknown = "on_surface_variant",
    shell = "on_surface_variant",
}

local WORKSPACE_HEADER_COLORS = {
    blocked = "error",
    working = "primary",
    done = "tertiary",
    idle = "secondary",
    unknown = "secondary",
    shell = "on_surface_variant",
}

local STATUS_PRIORITY = {
    blocked = 0,
    working = 1,
    done = 2,
    idle = 3,
    unknown = 4,
    shell = 5,
}

local STATUS_GLYPHS = {
    blocked = "alert-triangle",
    working = "player-play",
    done = "circle-check",
    idle = "moon",
    unknown = "terminal-2",
    shell = "terminal-2",
}

local closeButton = true
local pendingSeq = nil
local errorKey = nil
local shellsExpanded = false
local hoveredKey = nil
local render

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

local snapshot = fallbackSnapshot()

local function sendFocusAction(paneId)
    if pendingSeq ~= nil then
        return
    end
    local previous = noctalia.state.get("action")
    pendingSeq = (if type(previous) == "table" then previous.seq or 0 else 0) + 1
    errorKey = nil
    render()
    noctalia.state.set("action", {
        seq = pendingSeq,
        kind = "focus",
        pane_id = paneId,
    })
end

local function agentMeta(entry, title)
    local dir = type(entry.dir) == "string" and entry.dir or ""
    if dir == "" then
        return ""
    end
    local dirLower = string.lower(dir)
    local workspaceLower = type(entry.workspace) == "string" and string.lower(entry.workspace) or ""
    local titleLower = string.lower(title)
    if dirLower == workspaceLower or dirLower == titleLower then
        return ""
    end
    return dir
end

local function shellMeta(entry, title)
    local parts = {}
    local titleLower = string.lower(title)
    local workspace = type(entry.workspace) == "string" and entry.workspace or ""
    local workspaceLower = string.lower(workspace)
    if workspace ~= "" and workspaceLower ~= titleLower then
        table.insert(parts, workspace)
    end
    local dir = type(entry.dir) == "string" and entry.dir or ""
    if dir ~= "" then
        local dirLower = string.lower(dir)
        if dirLower ~= titleLower and dirLower ~= workspaceLower then
            table.insert(parts, dir)
        end
    end
    return table.concat(parts, " · ")
end

local function entryTooltip(entry)
    local parts = {}
    if type(entry.tab) == "string" and entry.tab ~= "" then
        table.insert(parts, noctalia.tr("tooltip_tab") .. ": " .. entry.tab)
    end
    if type(entry.dir) == "string" and entry.dir ~= "" then
        table.insert(parts, noctalia.tr("tooltip_dir") .. ": " .. entry.dir)
    end
    if type(entry.pane_id) == "string" and entry.pane_id ~= "" then
        table.insert(parts, noctalia.tr("tooltip_id") .. ": " .. entry.pane_id)
    end
    return table.concat(parts, " · ")
end

local function entryRow(entry, isShell)
    local title = entry.name ~= "" and entry.name or entry.pane_id
    local meta = if isShell then shellMeta(entry, title) else agentMeta(entry, title)
    local color = STATUS_COLORS[entry.status] or "on_surface_variant"
    local rowKey = "entry-" .. entry.pane_id
    local isHovered = hoveredKey == rowKey
    local isFocused = entry.focused == true
    local isBlocked = entry.status == "blocked"

    local fill = nil
    if isHovered then
        fill = "surface_container_highest/0.75"
    elseif isFocused then
        fill = "primary/0.16"
    elseif isBlocked then
        fill = "error/0.10"
    end

    local border = nil
    local borderWidth = nil
    if isBlocked then
        border = "error/0.6"
        borderWidth = 1
    elseif isFocused then
        border = "primary/0.45"
        borderWidth = 1
    end

    local leftChildren = {
        ui.label({
            text = title,
            fontSize = 13,
            fontWeight = if isShell then "normal" else "bold",
            color = "on_surface",
            maxLines = 1,
            flexGrow = if meta == "" then 1 else nil,
        }),
    }
    if meta ~= "" then
        table.insert(leftChildren, ui.label({
            text = meta,
            fontSize = 12,
            color = "on_surface_variant",
            maxLines = 1,
            flexGrow = 1,
        }))
    end

    local rowChildren = {
        ui.glyph({
            name = STATUS_GLYPHS[entry.status] or "terminal-2",
            size = 16,
            color = color,
        }),
        ui.row({ gap = 6, align = "center", flexGrow = 1, clip = true }, leftChildren),
    }

    if not isShell then
        table.insert(rowChildren, ui.label({
            text = noctalia.tr("item_" .. entry.status),
            fontSize = 11,
            fontWeight = "bold",
            color = color,
            maxLines = 1,
        }))
    end

    return ui.row({
        key = rowKey,
        gap = 8,
        paddingH = 8,
        paddingV = 6,
        minHeight = 32,
        radius = 6,
        align = "center",
        fill = fill,
        border = border,
        borderWidth = borderWidth,
        opacity = if pendingSeq ~= nil then 0.6 else 1,
        tooltip = entryTooltip(entry),
        onHover = "onRowHover",
        onClick = if pendingSeq == nil
            then function()
                sendFocusAction(entry.pane_id)
            end
            else nil,
    }, rowChildren)
end

local function groupByWorkspace(entries)
    local byName = {}
    local groups = {}

    for _, entry in ipairs(entries) do
        local name = type(entry.workspace) == "string" and entry.workspace or ""
        local group = byName[name]
        if group == nil then
            group = {
                name = name,
                entries = {},
                bestStatus = entry.status or "unknown",
                bestPriority = STATUS_PRIORITY[entry.status] or 99,
            }
            byName[name] = group
            table.insert(groups, group)
        end

        table.insert(group.entries, entry)
        local priority = STATUS_PRIORITY[entry.status] or 99
        if priority < group.bestPriority then
            group.bestPriority = priority
            group.bestStatus = entry.status
        end
    end

    table.sort(groups, function(a, b)
        if a.bestPriority ~= b.bestPriority then
            return a.bestPriority < b.bestPriority
        end
        local aNamed = a.name ~= ""
        local bNamed = b.name ~= ""
        if aNamed ~= bNamed then
            return aNamed
        end
        return string.lower(a.name) < string.lower(b.name)
    end)

    return groups
end

local function workspaceCard(group)
    local workspaceLabel = group.name ~= "" and group.name or noctalia.tr("panel_workspace_unassigned")
    local headerColor = WORKSPACE_HEADER_COLORS[group.bestStatus] or "secondary"

    local cardChildren = {
        ui.row({ gap = 6, align = "center" }, {
            ui.glyph({ name = "layout-board", size = 14, color = headerColor }),
            ui.label({
                text = workspaceLabel,
                fontSize = 13,
                fontWeight = "bold",
                color = headerColor,
                flexGrow = 1,
                maxLines = 1,
            }),
        }),
    }

    for _, entry in ipairs(group.entries) do
        table.insert(cardChildren, entryRow(entry, false))
    end

    return ui.column({ gap = 4, padding = 8, radius = 8, fill = "surface_container/0.35" }, cardChildren)
end

local function shellsCard(shells)
    local shellRows = {}
    for _, entry in ipairs(shells) do
        table.insert(shellRows, entryRow(entry, true))
    end
    return ui.column({ gap = 2, padding = 6, radius = 8, fill = "surface_container/0.35" }, shellRows)
end

local function renderOffline(state)
    local detailKey = state == "offline" and "detail_offline" or "detail_unknown"
    return ui.column({ gap = 10, padding = 12, radius = 8, fill = "surface_container/0.35" }, {
        ui.row({ gap = 8, align = "center" }, {
            ui.glyph({ name = "terminal-2", size = 20, color = "on_surface_variant" }),
            ui.label({
                text = noctalia.tr(detailKey),
                color = "on_surface_variant",
                fontSize = 12,
                flexGrow = 1,
            }),
        }),
    })
end

render = function()
    local state = snapshot.state or "unknown"
    local headerChildren = {
        ui.glyph({ name = "terminal-2", size = 20, color = "primary" }),
        ui.label({ text = noctalia.tr("panel_title"), fontSize = 16, fontWeight = "bold", flexGrow = 1 }),
        ui.button({
            glyph = "refresh",
            variant = "ghost",
            tooltip = noctalia.tr("panel_refresh"),
            onClick = "onRefreshClicked",
        }),
    }
    if closeButton then
        table.insert(headerChildren, ui.button({
            glyph = "close",
            variant = "ghost",
            onClick = "onCloseClicked",
        }))
    end

    local children = { ui.row({ align = "center", gap = 6 }, headerChildren) }
    if errorKey then
        table.insert(children, ui.label({ text = noctalia.tr(errorKey), color = "error" }))
    end

    if snapshot.running ~= true then
        table.insert(children, renderOffline(state))
        panel.render(ui.column({ flexGrow = 1, gap = 10, padding = 12 }, children))
        return
    end

    local rows = {}
    local agents = type(snapshot.agents) == "table" and snapshot.agents or {}
    local shells = type(snapshot.shells) == "table" and snapshot.shells or {}

    if #agents > 0 then
        for _, group in ipairs(groupByWorkspace(agents)) do
            table.insert(rows, workspaceCard(group))
        end
    end

    if #shells > 0 then
        local showShells = #agents == 0 or shellsExpanded
        if #agents > 0 then
            table.insert(rows, ui.button({
                key = "toggle-shells",
                glyph = if showShells then "chevron-down" else "chevron-right",
                text = noctalia.tr("panel_shells_section", { count = tostring(#shells) }),
                variant = "ghost",
                contentAlign = "start",
                controlSize = "sm",
                onClick = "onToggleShellsClicked",
            }))
        else
            table.insert(rows, ui.label({
                text = noctalia.tr("panel_shells_section", { count = tostring(#shells) }),
                fontSize = 12,
                fontWeight = "bold",
                color = "on_surface_variant",
            }))
        end
        if showShells then
            table.insert(rows, shellsCard(shells))
        end
    end

    if #rows == 0 then
        table.insert(rows, ui.label({
            text = noctalia.tr("panel_empty"),
            color = "on_surface_variant",
            fontSize = 12,
        }))
    end

    table.insert(children, ui.scroll({ flexGrow = 1, gap = 8 }, rows))
    panel.render(ui.column({ flexGrow = 1, gap = 8, padding = 12 }, children))
end

function onRefreshClicked()
    noctalia.state.set("refresh", (noctalia.state.get("refresh") or 0) + 1)
end

function onCloseClicked()
    panel.close()
end

function onToggleShellsClicked()
    shellsExpanded = not shellsExpanded
    render()
end

function onRowHover(state, key)
    if state == "true" and type(key) == "string" and key ~= "" then
        if hoveredKey ~= key then
            hoveredKey = key
            render()
        end
    elseif hoveredKey == key or key == nil or key == "" then
        if hoveredKey ~= nil then
            hoveredKey = nil
            render()
        end
    end
end

function onOpen(_context)
    pendingSeq = nil
    errorKey = nil
    shellsExpanded = false
    hoveredKey = nil
    closeButton = noctalia.getSetting("shell.show_close_buttons") ~= false
    snapshot = noctalia.state.get("status") or fallbackSnapshot()
    noctalia.state.set("refresh", (noctalia.state.get("refresh") or 0) + 1)
    render()
end

function onClose()
    pendingSeq = nil
    hoveredKey = nil
end

noctalia.state.watch("actionResult", function(result)
    if pendingSeq == nil or type(result) ~= "table" or result.seq ~= pendingSeq then
        return
    end
    pendingSeq = nil
    if result.ok then
        panel.close()
    else
        errorKey = "panel_focus_failed"
        render()
    end
end)

noctalia.state.watch("status", function(value)
    if type(value) == "table" then
        snapshot = value
        render()
    end
end)
