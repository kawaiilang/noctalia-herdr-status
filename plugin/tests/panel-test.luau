local function findNodes(node, kind, out)
    out = out or {}
    if type(node) ~= "table" then
        return out
    end
    if node.kind == kind then
        table.insert(out, node)
    end
    for _, child in ipairs(node.children or {}) do
        findNodes(child, kind, out)
    end
    return out
end

local function findButtons(node)
    return findNodes(node, "button")
end

local function findByKey(node, key)
    if type(node) ~= "table" then
        return nil
    end
    if node.props and node.props.key == key then
        return node
    end
    for _, child in ipairs(node.children or {}) do
        local hit = findByKey(child, key)
        if hit ~= nil then
            return hit
        end
    end
    return nil
end

local function labelTexts(node)
    local texts = {}
    for _, lbl in ipairs(findNodes(node, "label")) do
        table.insert(texts, lbl.props.text)
    end
    return texts
end

-- Offline state renders stopped message without an Open Herdr button
noctalia.state.set("status", {
    state = "offline",
    running = false,
    counts = { blocked = 0, working = 0, done = 0, idle = 0, unknown = 0, agents = 0, shells = 0, total = 0 },
    agents = {},
    shells = {},
})
onOpen({})
assert(values.refresh == 1, "onOpen must request refresh")
assert(displayed.tree ~= nil)
for _, btn in ipairs(findButtons(displayed.tree)) do
    assert(btn.props.glyph == "refresh" or btn.props.glyph == "close", "offline panel must not expose launch CTA")
end

-- Online state groups agents by workspace with highest-urgency workspace first and collapses shells by default
noctalia.state.set("status", {
    state = "blocked",
    running = true,
    counts = { blocked = 1, working = 0, done = 0, idle = 1, unknown = 1, agents = 3, shells = 2, total = 5 },
    agents = {
        {
            pane_id = "p7",
            name = "reviewer",
            agent = "codex",
            status = "blocked",
            dir = "nixos",
            workspace = "infra",
            tab = "review",
            focused = false,
        },
        {
            pane_id = "p6",
            name = "agy",
            agent = "agy",
            status = "idle",
            dir = "math",
            workspace = "math",
            tab = "agy",
            focused = false,
        },
        {
            pane_id = "p8",
            name = "builder",
            agent = "pi",
            status = "unknown",
            dir = "nixos",
            workspace = "infra",
            tab = "build",
            focused = true,
        },
    },
    shells = {
        {
            pane_id = "p9",
            name = "nixos",
            agent = "",
            status = "shell",
            dir = "nixos",
            workspace = "infra",
            tab = "2",
            focused = false,
        },
        {
            pane_id = "p10",
            name = "home",
            agent = "",
            status = "shell",
            dir = "home",
            workspace = "",
            tab = "1",
            focused = false,
        },
    },
})

-- Header + scroll directly (no redundant summary card)
assert(#displayed.tree.children == 2)
local scroll = displayed.tree.children[2]
assert(scroll.kind == "scroll")

-- Workspace cards ordered by urgency: infra (blocked) before math (idle), with no per-card count summary
local infraCard = scroll.children[1]
local mathCard = scroll.children[2]
assert(#infraCard.children[1].children == 2, "workspace header must omit redundant count summary")
assert(infraCard.children[1].children[2].props.text == "infra")
assert(infraCard.children[1].children[2].props.color == "error")
assert(mathCard.children[1].children[2].props.text == "math")
assert(mathCard.children[1].children[2].props.color == "secondary")

-- No label uses unsupported wrap prop
for _, lbl in ipairs(findNodes(displayed.tree, "label")) do
    assert(lbl.props.wrap == nil, "label must not emit unsupported wrap prop")
end

-- Agent rows split left (title + subtle dir) and right (status label), hiding tab/pane_id in tooltip
local p7Row = findByKey(displayed.tree, "entry-p7")
assert(p7Row ~= nil and p7Row.kind == "row")
local p7Labels = labelTexts(p7Row)
assert(#p7Labels == 3 and p7Labels[1] == "reviewer" and p7Labels[2] == "nixos" and p7Labels[3] == "item_blocked")
assert(p7Row.props.border == "error/0.6")
assert(p7Row.props.tooltip == "tooltip_tab: review · tooltip_dir: nixos · tooltip_id: p7")

local p6Row = findByKey(displayed.tree, "entry-p6")
assert(p6Row ~= nil)
local p6Labels = labelTexts(p6Row)
assert(#p6Labels == 2 and p6Labels[1] == "agy" and p6Labels[2] == "item_idle", "dir matching workspace must be omitted")

local p8Row = findByKey(displayed.tree, "entry-p8")
assert(p8Row ~= nil)
local p8Labels = labelTexts(p8Row)
assert(p8Labels[3] == "item_unknown")
assert(p8Row.props.fill == "primary/0.16" and p8Row.props.border == "primary/0.45", "focused row must be highlighted")

-- Hover highlights row and restores on leave
onRowHover("true", "entry-p7")
assert(findByKey(displayed.tree, "entry-p7").props.fill == "surface_container_highest/0.75")
onRowHover("false", "entry-p7")
assert(findByKey(displayed.tree, "entry-p7").props.fill == "error/0.10")

-- Shells are collapsed by default when agents exist
local toggleBtn = findByKey(displayed.tree, "toggle-shells")
assert(toggleBtn ~= nil and toggleBtn.props.glyph == "chevron-right")
assert(toggleBtn.props.text == "panel_shells_section:2")
assert(findByKey(displayed.tree, "entry-p9") == nil, "shells must be collapsed initially when agents are present")

-- Clicking toggle expands shells in a flat card without redundant right-side status text
onToggleShellsClicked()
toggleBtn = findByKey(displayed.tree, "toggle-shells")
assert(toggleBtn.props.glyph == "chevron-down")
local p9Row = findByKey(displayed.tree, "entry-p9")
assert(p9Row ~= nil)
local p9Labels = labelTexts(p9Row)
assert(#p9Labels == 2 and p9Labels[1] == "nixos" and p9Labels[2] == "infra")
assert(p9Row.props.tooltip == "tooltip_tab: 2 · tooltip_dir: nixos · tooltip_id: p9")
local p10Row = findByKey(displayed.tree, "entry-p10")
assert(p10Row ~= nil)
local p10Labels = labelTexts(p10Row)
assert(#p10Labels == 1 and p10Labels[1] == "home")

-- Re-opening resets collapsed shell state
onOpen({})
assert(findByKey(displayed.tree, "entry-p9") == nil)

-- Focus action flow with pending lock, failure, stale reply rejection, and success close
local focusRow = findByKey(displayed.tree, "entry-p7")
assert(type(focusRow.props.onClick) == "function")
focusRow.props.onClick()
assert(values.action.kind == "focus" and values.action.pane_id == "p7")
assert(panelClosedCount == 0, "the panel must wait for confirmation")
assert(findByKey(displayed.tree, "entry-p6").props.onClick == nil, "rows must be locked while focus is pending")
assert(findByKey(displayed.tree, "entry-p6").props.opacity == 0.6)
local failedSeq = values.action.seq
noctalia.state.set("actionResult", { seq = failedSeq, kind = "focus", ok = false })
assert(panelClosedCount == 0)
assert(displayed.tree.children[2].props.text == "panel_focus_failed")
findByKey(displayed.tree, "entry-p7").props.onClick()
assert(values.action.seq > failedSeq)
noctalia.state.set("actionResult", { seq = failedSeq, kind = "focus", ok = true })
assert(panelClosedCount == 0, "a stale reply must not close the panel")
noctalia.state.set("actionResult", { seq = values.action.seq, kind = "focus", ok = true })
assert(panelClosedCount == 1)

-- Shells-only state expands shells automatically without a collapse toggle
noctalia.state.set("status", {
    state = "shells",
    running = true,
    counts = { blocked = 0, working = 0, done = 0, idle = 0, unknown = 0, agents = 0, shells = 1, total = 1 },
    agents = {},
    shells = {
        {
            pane_id = "p9",
            name = "shell",
            agent = "",
            status = "shell",
            dir = "nixos",
            workspace = "infra",
            tab = "1",
            focused = false,
        },
    },
})
assert(findByKey(displayed.tree, "toggle-shells") == nil)
local autoShell = findByKey(displayed.tree, "entry-p9")
assert(autoShell ~= nil)
local autoShellLabels = labelTexts(autoShell)
assert(#autoShellLabels == 2 and autoShellLabels[1] == "shell" and autoShellLabels[2] == "infra · nixos")

onRefreshClicked()
assert(values.refresh == 3)
print("Herdr status panel fixtures passed")
