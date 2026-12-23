-- agenticapps flow-overview plugin (installed by bind-flow-overview.sh; edits are replaced)
-- A Rex block that shows metadata about the coding agent in the pane next to it.
-- flow-overview pushes the values in with the set method.
-- Written against Rex Server 1.1.0-preview.2. The Lua block API is undocumented and may change.
local FIELDS = {
  "agent", "name", "repo", "branch", "dir", "ctx", "ctx_note", "week", "week_note", -- Session
  "state", "since", "plan",                                                         -- Plan
  "decisions",                                                                      -- Decisions: one per line
  "remote", "dirty", "prs",                                                         -- Repo: prs one per line
  "flow", "beads",                                                                  -- Flow
  "live",                                                                           -- Live: "key value" per line
}
local args = { at = "string?" }
for _, f in ipairs(FIELDS) do args[f] = "string?" end

local P = rex.block_type{
  name = "dev.factiv.overview.panel",
  title = "Agent overview",
  description = "Shows metadata about the coding agent in the pane next to it. Agents and hooks push values in with the set method.",
  options = { agent_block = "string?" },
}

-- Per agent pane: v_<field> its value, at_<field> the time of the event that set
-- it. The variable outlives a closed panel, self.state a plugin reload.
local panes = {}
local function store(self)
  local key = self.options and self.options.agent_block or ""
  self.state = self.state or {}
  for k, v in pairs(panes[key] or {}) do if self.state[k] == nil then self.state[k] = v end end
  panes[key] = self.state
  return self.state
end
rex.on("block_closed", function(_, ev) if ev and ev.block_id then panes[ev.block_id] = nil end end)

local style = rex.tui.style
local heading = style{ bold = true, fg = { light = "#b45309", dark = "#d7875f" } }
local rule = style{ fg = { light = "#c4c4c4", dark = "#4e4e4e" } }
local label = style{ fg = { light = "#6b7280", dark = "#8a8a8a" } }
local strong = style{ bold = true }
local faint = style{ dim = true }
local plainbar = style{ fg = { light = "#1f2937", dark = "#f5f5f5" } }
local good = style{ fg = { light = "#15803d", dark = "#87af5f" } }
local warn = style{ fg = { light = "#a16207", dark = "#e5c07b" } }
local bad = style{ fg = { light = "#b91c1c", dark = "#e06c75" } }
local track = style{ fg = { light = "#d4d4d4", dark = "#3a3a3a" } }
local STATE = { idle = good, done = good, working = warn, busy = warn, shell = warn, waiting = bad, blocked = bad }
local BAR, LBL = 10, 7

local function width(s)
  local ok, n = pcall(rex.text.width, s)
  if ok and type(n) == "number" then return n end
  return #s
end
local function fit(text, w)
  text = tostring(text)
  if w <= 0 then return "" end
  if width(text) <= w then return text end
  local ok, t = pcall(rex.text.truncate, text, w)
  if ok and type(t) == "string" and width(t) <= w then return t end
  return text:sub(1, w)
end
local function lines(text)
  local out = {}
  for l in tostring(text or ""):gmatch("[^\n]+") do out[#out + 1] = l end
  return out
end
local function has(v) return v ~= nil and v ~= "" end
local function join(a, b) if has(a) and has(b) then return a .. " · " .. b end return has(a) and a or (has(b) and b or nil) end

function P:draw(frame)
  local kept, s = store(self), {}
  for _, f in ipairs(FIELDS) do s[f] = kept["v_" .. f] end
  s.updated = kept.updated
  local w, h, y, any = frame.width, frame.height, 1, false
  local function head(title, detail)
    if y > 1 then y = y + 1 end
    if y > h then return false end
    any = true
    local x = frame:print(1, y, rule("── "), heading(fit(title, math.max(1, w - 4))), " ")
    local d = has(detail) and (" " .. fit(detail, math.max(0, w - x - 3))) or ""
    local n = w - x + 1 - width(d)
    if n > 0 then x = frame:print(x, y, rule(string.rep("─", n))) end
    if d ~= "" and x <= w then frame:print(x, y, label(d)) end
    y = y + 1
    return true
  end
  local function row(name, ...)
    if y > h then return end
    frame:print(1, y, label(fit(name, LBL)))
    frame:print(LBL + 2, y, ...)
    y = y + 1
  end
  local function text(v, st)
    if y > h then return end
    local t = fit(v, w)
    frame:print(1, y, st and st(t) or t)
    y = y + 1
  end
  local vw = math.max(1, w - LBL - 1)
  local function bar(name, v, note)
    local pct = tonumber(tostring(v):match("(%d+)"))
    if not pct or vw < BAR + 6 then return row(name, fit(join(v, note) or "", vw)) end
    pct = math.max(0, math.min(100, pct))
    local n = math.floor(pct * BAR / 100 + 0.5)
    if pct > 0 and n == 0 then n = 1 end
    local lv = pct >= 85 and bad or pct >= 60 and warn or plainbar
    local num = string.format("%4d%%", pct)
    local rest = has(note) and ("  " .. fit(note, math.max(0, vw - BAR - 7))) or ""
    row(name, lv(string.rep("█", n)), track(string.rep("█", BAR - n)), strong(num), label(rest))
  end

  if has(s.agent) or has(s.name) or has(s.dir) or has(s.ctx) or has(s.week) or has(s.repo) then
    if head("Session", join(s.repo, s.branch)) then
      if has(s.agent) or has(s.name) then row("agent", fit(join(s.agent, s.name), vw)) end
      if has(s.dir) then row("dir", fit(s.dir, vw)) end
      if has(s.ctx) then bar("ctx", s.ctx, s.ctx_note) end
      if has(s.week) then bar("week", s.week, s.week_note) end
    end
  end
  if has(s.plan) or has(s.state) then
    local st = STATE[s.state or ""]
    if head("Plan", join(s.state, s.since)) then
      if has(s.plan) then for _, l in ipairs(lines(s.plan)) do text(l, strong) end
      elseif st then text("● " .. s.state, st) end
    end
  end
  if has(s.decisions) then
    local ls = lines(s.decisions)
    if head("Decisions", tostring(#ls)) then for _, l in ipairs(ls) do text(l) end end
  end
  if has(s.flow) or has(s.beads) then
    if head("Flow") then
      if has(s.beads) then row("beads", fit(s.beads, vw)) end
      if has(s.flow) then row("open", fit(s.flow, vw)) end
    end
  end
  if has(s.remote) or has(s.dirty) or has(s.prs) then
    if head("Repo", s.remote) then
      if has(s.dirty) then row("dirty", fit(s.dirty, vw)) end
      for _, l in ipairs(lines(s.prs)) do text(l) end
    end
  end
  if has(s.live) then
    if head("Live") then
      local ls, kw = lines(s.live), 1
      for _, l in ipairs(ls) do local k = l:match("^(%S+)%s") if k then kw = math.max(kw, width(k)) end end
      kw = math.min(kw, math.max(1, w - 4))
      for _, l in ipairs(ls) do
        local k, v = l:match("^(%S+)%s+(.*)$")
        if k and y <= h then
          frame:print(1, y, label(fit(k, kw)))
          frame:print(kw + 3, y, fit(v, math.max(1, w - kw - 2)))
          y = y + 1
        else text(l) end
      end
    end
  end
  if not any then frame:print(1, 1, faint(fit("Agent overview: waiting for data", w))) end
  if s.updated and h > y then frame:print(1, h, faint(fit("updated " .. s.updated, w))) end
end

P.methods.set = {
  description = "Set any of the fields this panel shows. Fields left out keep their value. An empty string clears a field. at is the time of the event: a field already set by a later event is left alone. decisions, prs and live take one entry per line.",
  args = args,
  run = function(self, a)
    local s, at = store(self), tonumber(a and a.at) or os.time()
    local changed = false
    for _, f in ipairs(FIELDS) do
      if a and a[f] ~= nil and at >= (s["at_" .. f] or 0) then s["v_" .. f], s["at_" .. f], changed = a[f], at, true end
    end
    if changed then
      s.updated = os.date("%H:%M:%S")
      self:redraw()
    end
    return { ok = true }
  end,
}

-- Close with the agent pane it belongs to.
P.on.block_closed = function(self, ev)
  local mine = self.options and self.options.agent_block
  if mine and ev and ev.block_id == mine then self:close() end
end
