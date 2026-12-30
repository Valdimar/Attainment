--Copyright (c) 2014, Byrthnoth. nui window (c) 2026, Valdimar.
--All rights reserved. Same BSD licence as attainment.lua.

-- ui_nui.lua: Attainment's window, drawn with nui (https://github.com/jintawk/nui) in the game's
-- own window frames, fonts and gauges. It reads the addon's globals (xp, lp, cp, ep, sparks,
-- accolades, dynamis, abyssea, zone_kind) and knows nothing about packets.
--
-- Everything is laid out at (0, 0) in the game's UI units and moved with layer_pos, so dragging
-- costs nothing and the layer is only re-sent when its text changes.

local Layer = require('layer')

local M = {
    active = false,      -- nui started and drawing
    mode = 'none',       -- 'none' | 'waiting' | 'nui' | 'failed'
    message = '',
}

local nui
local LAYER_ID, LAYER_Z = 1, 0
local f, screen_w, screen_h = 1, 1920, 1080
local moji                         -- body font advances, ASCII 0x20..0x7F
local wtitle_adv                   -- window-title font advances, ASCII 0x20..0x7E
local retry_at, wait_started
local wt_next = 0
local last_text, last_x, last_y
local win = {x = 0, y = 0, w = 300, h = 100}
local header = {x0 = 0, y0 = 0, x1 = 0, y1 = 0}   -- (1.24) the - / + button, local units
local drag, hover_header
local hover_key = nil       -- the row under the mouse ('all' when collapsed), for the hover box
local hit_rows, body_y0 = {}, nil
local mouse_ux, mouse_uy = 0, 0
local TIP_ID, TIP_Z = 6, 5
local tip_sent, tip_w, tip_h = nil, 0, 0
-- docking (to GearLens, or any addon with a dock host): the host's panel in window pixels
local host = nil            -- {name, x, y, w, h, shown, seen}
local width_override = nil  -- units, while docked above / below with matching width
local hello_next, hello_until = 0, 0
local hello_tries = 0       -- (1.17) hellos since we last heard from the host
local SNAP = 14             -- units: how close an edge has to come to snap
local HOSTS = {gearlens = 'gl'}   -- dock target -> its command
local user_hidden, zoning, cutscene = false, false, false
local cutscene_next = 0

-- colours, RRGGBBAA
local WHITE, DIM, FAINT = 'FFFFFFFF', 'A8B0BCFF', '6E7684FF'
local GOLD, GREEN, YELLOW, RED, CAPPED = 'FFD98AFF', '7CD97CFF', 'FFD24AFF', 'FF6B5AFF', '5AB4E6FF'
local LINE = '55606EFF'
local TINT = {
    xp = 'FFD98AFF', merits = '8FE07CFF', jp = 'C89BFFFF', ml = 'FFA060FF',
}
local LIGHTS = {   -- name, field, cap, colour
    {'Pearl',  'pearlescent', 230, 'F0F0F0FF'},
    {'Azure',  'azure',       255, '5A96FFFF'},
    {'Ebon',   'ebon',        200, '9A78C8FF'},
    {'Ruby',   'ruby',        255, 'FF5A5AFF'},
    {'Gold',   'golden',      200, 'FFD24AFF'},
    {'Amber',  'amber',       255, 'FFA030FF'},
    {'Silver', 'silvery',     200, 'C8D0DCFF'},
}
-- (1.12) the order the game lists lights in (/heal): for the collapsed line and its hover box
local MINI_LIGHTS = {'pearlescent', 'ebon', 'golden', 'silvery', 'azure', 'ruby', 'amber'}
-- (1.33) what each light does, for the hover box (BG-Wiki's Abyssea Lights page, in 1-3 words)
local LIGHT_DOES = {
    pearlescent = 'More chests', ebon = 'Boosts all lights', golden = 'More EXP', silvery = 'More cruor',
    azure = 'Better blue chests', ruby = 'Better red chests', amber = 'Better gold chests',
}
-- (1.34) light targets from //att lights: lo, hi (hi nil = no upper limit), or nil when none is set
local function light_target(field)
    local t = settings.nui.lights
    local v = t and tostring(t[field] or '') or ''
    local lo, hi = v:match('^(%d+)%-(%d+)$')
    if lo then return tonumber(lo), tonumber(hi) end
    local n = tonumber(v)
    if not n then return nil end
    if n == 0 then return 0, 0 end
    return n, nil
end
-- 'ok' (on target), 'over', 'low', or nil with no target; and the target as text
local function light_state(field, v)
    local lo, hi = light_target(field)
    if not lo then return nil end
    local txt = hi == 0 and 'aim 0' or (hi and ('aim ' .. lo .. '-' .. hi) or ('aim ' .. lo .. '+'))
    if hi and v > hi then return 'over', txt end
    if v < lo then return 'low', txt end
    return 'ok', txt
end
local LIGHT_BY_FIELD = {}
for _, l in ipairs(LIGHTS) do LIGHT_BY_FIELD[l[2]] = l end
local DYNA_KIS = {   -- dynamis._KIs key, label, colour
    {'Crimson',   'Crim',  'E04848FF'},
    {'Azure',     'Azure', '4C84E8FF'},
    {'Amber',     'Amber', 'E8A838FF'},
    {'Alabaster', 'Alab',  'ECECECFF'},
    {'Obsidian',  'Obsid', '8C8C9CFF'},
}

local function S() return settings.nui end

local function say(msg) windower.add_to_chat(207, 'Attainment: ' .. msg) end

---------------------------------------------------------------------------------------------------
-- small helpers
---------------------------------------------------------------------------------------------------
local function clean(s)
    return (tostring(s):gsub('[^\32-\126]', '?'))
end

local function tw(s)
    s = tostring(s)
    local w = 0
    for i = 1, #s do
        local c = s:byte(i)
        if c < 32 or c > 126 then c = 63 end
        w = w + (moji and moji[c - 31] or 7)
    end
    return w
end

local function comma(n)
    n = math.floor(tonumber(n) or 0)
    local s = tostring(math.abs(n))
    local out = s:reverse():gsub('(%d%d%d)', '%1,'):reverse():gsub('^,', '')
    return (n < 0 and '-' or '') .. out
end

local function clamp01(v)
    v = tonumber(v) or 0
    if v ~= v then return 0 end   -- NaN
    return v < 0 and 0 or (v > 1 and 1 or v)
end

local function rate_str(r)
    r = tonumber(r) or 0
    if r <= 0 then return '- / hr' end
    if r >= 1000000 then return string.format('%.1fM / hr', math.floor(r / 100000) / 10) end   -- 1.4M / hr
    if r >= 10000 then return string.format('%dk / hr', math.floor(r / 1000)) end   -- 35k / hr
    return string.format('%.1fk / hr', math.floor(r / 100) / 10)                      -- 8.5k / hr
end

local function hms(sec)
    sec = math.max(0, math.floor(sec))
    return string.format('%d:%02d:%02d', math.floor(sec / 3600), math.floor(sec % 3600 / 60), sec % 60)
end

local function time_colour(minutes)
    if minutes <= 5 then return RED elseif minutes <= 10 then return YELLOW end
    return GREEN
end

-- (1.14) Abyssea's time: the visitant minutes, or on entry the 5 minutes to get Visitant Status (to the second)
-- until the game's first visitant message. Returns the text ('4:32' / '27m' / '?'), its colour, and whether it's
-- the entry countdown.
local function abyssea_time()
    local g = abyssea.grace_until
    if g then
        local left = g - os.clock()
        if left > 0 then
            left = math.floor(left)
            return string.format('%d:%02d', math.floor(left / 60), left % 60), left <= 60 and RED or YELLOW, true
        end
        return '?', DIM, false
    end
    local t = tonumber(abyssea.time_remaining) or 0
    if t > 0 then return t .. 'm', time_colour(t), false end
    return '?', DIM, false
end

local function section_on(name)
    local v = tostring(S().sections[name] or 'on'):lower()
    if v == 'auto' then
        if name == 'xp' then
            return (tonumber(xp.job_level) or 0) > 0 and (tonumber(xp.job_level) or 0) < 99
        end
        return true
    end
    return v == 'on' or v == 'true'
end

---------------------------------------------------------------------------------------------------
-- what goes in the window
---------------------------------------------------------------------------------------------------
local function job_string()
    if not xp.job_abbr or xp.job_abbr == 0 then return '' end
    local s = string.format('%s%d', xp.job_abbr, tonumber(xp.job_level) or 0)
    if xp.sub_job_abbr and xp.sub_job_abbr ~= 0 and (tonumber(xp.sub_job_level) or 0) > 0 then
        s = s .. string.format('/%s%d', xp.sub_job_abbr, xp.sub_job_level)
    end
    return s
end

-- the frame's title, like GearLens's: "Attainment  WAR99/NIN53"
local function frame_title()
    local job = job_string()
    local t = S().title or 'Attainment'
    if job ~= '' and tostring(S().job_in_title) ~= 'off' then t = t .. '  ' .. job end
    return clean(t)
end

-- the window-title font's width (the game right-aligns the title, ending 47 from the right edge)
local function wtw(s)
    local w = 0
    for i = 1, #s do
        local c = s:byte(i)
        if c < 32 or c > 126 then c = 63 end
        w = w + (wtitle_adv and wtitle_adv[c - 31] or 7)
    end
    return w
end

local STALE_AFTER = 120      -- seconds without a gain before a rate is shown dimmed
local STALE = '5A626EFF'

local function dur_str(sec)
    sec = math.max(0, math.floor(sec))
    if sec < 3600 then return string.format('%dm', math.floor(sec / 60)) end
    return string.format('%dh%02dm', math.floor(sec / 3600), math.floor(sec % 3600 / 60))
end

-- everything known about one kind of point
local function row_info(key)
    local now = os.clock()
    local r
    if key == 'xp' then
        r = {key = key, name = 'Experience', label = 'EXP', unit = 'EXP', cur = xp.current, need = xp.tnl,
            rate = xp.rate, best = xp.best, total = xp.total, gains = xp.gains, last = xp.last_gain,
            value = comma(xp.current) .. ' / ' .. comma(xp.tnl), next_name = 'next level', tint = TINT.xp}
    elseif key == 'merits' then
        local merits = math.floor(lp.current / lp.tnm * 100) / 100 + lp.number_of_merits
        local capped = lp.current / lp.tnm + lp.number_of_merits >= lp.maximum_merits
        if capped then merits = lp.maximum_merits end
        r = {key = key, name = 'Merit Points', label = 'Merits', unit = 'LP', cur = lp.current, need = lp.tnm,
            rate = xp.rate, best = xp.best, total = lp.total, gains = lp.gains, last = xp.last_gain,
            value = string.format('%.2f / %d', merits, lp.maximum_merits), capped = capped,
            next_name = 'next merit', tint = TINT.merits,
            capped_msg = 'Merits are capped: limit points are being lost.'}
    elseif key == 'jp' then
        local jp = math.floor(cp.current / cp.tnjp * 100) / 100 + cp.number_of_job_points
        local capped = cp.current / cp.tnjp + cp.number_of_job_points >= cp.maximum_job_points
        if capped then jp = cp.maximum_job_points end
        r = {key = key, name = 'Job Points', label = 'Job Pts', unit = 'CP', cur = cp.current, need = cp.tnjp,
            rate = cp.rate, best = cp.best, total = cp.total, gains = cp.gains, last = cp.last_gain,
            value = string.format('%.2f / %d', jp, cp.maximum_job_points), capped = capped,
            next_name = 'next JP', tint = TINT.jp,
            capped_msg = 'Job points are capped: capacity points are being lost.'}
    elseif key == 'ml' then
        local tnml = tonumber(ep.tnml) or 0
        local ml = tonumber(ep.master_level) or 0
        -- level sync: the game's own Master Level (0x061) drops below the one your EP shows
        local synced = (tonumber(ep.synced_master_level) or ml) < ml
        r = {key = key, name = 'Master Level', label = 'ML ' .. ml .. (synced and ' (sync)' or ''), unit = 'EP', cur = ep.current, need = tnml,
            rate = ep.rate, best = ep.best, total = ep.total, gains = ep.gains, last = ep.last_gain,
            value = tnml > 0 and (comma(ep.current) .. ' / ' .. comma(tnml)) or comma(ep.current),
            next_name = 'ML ' .. (ml + 1), tint = TINT.ml}
    end
    r.stale = (tonumber(r.rate) or 0) > 0 and (now - (r.last or 0)) > STALE_AFTER
    r.frac = r.capped and 1 or ((r.need or 0) > 0 and r.cur / r.need or 0)
    r.vcol = r.capped and CAPPED or WHITE
    if r.capped then r.tint = CAPPED end
    -- the right-hand text: the rate (dimmed once it's old)
    if r.capped then
        r.right, r.rcol = 'capped', CAPPED
    else
        r.right = rate_str(r.rate)
        r.rcol = r.stale and STALE or FAINT
    end
    return r
end

local function point_rows()
    local rows = {}
    for _, key in ipairs({'xp', 'merits', 'jp', 'ml'}) do
        if section_on(key) then rows[#rows + 1] = row_info(key) end
    end
    return rows
end

-- (1.22) the minimized strip: no frame, short labels, each number in its row's gauge colour
--   town:     Me 12.88  JP 287.7  ML 20     (E 36% below 99)
--   Abyssea:  27m  55 1 0 0 0 24 184        (V 4:32 while you still need Visitant Status)
--   Dynamis:  1:10:00  O X O X X            (the granules in their colours)
local SHORT = {xp = 'E', merits = 'Me', jp = 'JP', ml = 'ML'}   -- (1.23) Me / JP / ML

local function strip_parts()
    local parts = {}
    if zone_kind == 'dynamis' and dynamis.seconds_left and section_on('zone') then
        parts[#parts + 1] = {hms(dynamis.seconds_left), time_colour(dynamis.seconds_left / 60)}
        parts[#parts + 1] = {' ', DIM}
        for _, k in ipairs(DYNA_KIS) do
            local have = dynamis._KIs[k[1]]
            parts[#parts + 1] = {' ' .. (have and 'O' or 'X'), have and k[3] or FAINT}
        end
        return parts
    elseif zone_kind == 'abyssea' and section_on('zone') then
        local tt, tc, grace = abyssea_time()
        if grace then parts[#parts + 1] = {'V ', FAINT} end
        parts[#parts + 1] = {tt, tc}
        parts[#parts + 1] = {' ', DIM}
        for _, key in ipairs(MINI_LIGHTS) do
            local l = LIGHT_BY_FIELD[key]
            local v = tonumber(abyssea[key]) or 0
            local st = light_state(key, v)
            parts[#parts + 1] = {' ' .. v, st == 'over' and RED or (v >= l[3] and CAPPED or l[4])}
        end
        return parts
    end
    for _, r in ipairs(point_rows()) do
        local v
        if r.key == 'xp' then
            v = string.format('%d%%', math.floor(clamp01(r.frac) * 100))
        elseif r.key == 'ml' then
            v = tostring(tonumber(ep.master_level) or 0) .. (r.label:find('(sync)', 1, true) and ' sync' or '')
        else
            local n = tonumber((r.value:match('^%s*([%d%.]+)'))) or 0
            v = r.key == 'jp' and string.format('%.1f', math.floor(n * 10) / 10) or string.format('%.2f', n)
        end
        parts[#parts + 1] = {(#parts > 0 and '  ' or '') .. SHORT[r.key] .. ' ', FAINT}
        parts[#parts + 1] = {v, r.tint}
    end
    if #parts == 0 then parts[1] = {'Attainment', DIM} end
    return parts
end

-- (1.27) a button like Nexus's and PREMAforge's: a dark square with a light outline; under the mouse the outline
-- turns bright and the label white
-- (1.32) PREMAforge's button: label width + 14 wide, 17 tall (its 17 px line + 2, less 1 at top and
-- bottom), the label 7 in from the left, the same colours, and lit the same way under the mouse
local BTN_H = 17
local function btn_w(label) return tw(label) + 14 end
local function draw_button(layer, x, y, label, hot)
    local w = btn_w(label)
    local edge = hot and 'E6EEFFFF' or '8296BED2'
    layer:rect(x + 1, y + 1, x + w - 1, y + BTN_H - 1, hot and '4A6496F0' or '2D374BC8')   -- inside
    layer:text(x + 7, y, label, hot and 'FFFFFFFF' or 'B4BCC8FF')
    -- the outline last, as four lines: the font's dark edge would paint over a top line drawn first
    layer:rect(x, y, x + w, y + 1, edge)
    layer:rect(x, y + BTN_H - 1, x + w, y + BTN_H, edge)
    layer:rect(x, y, x + 1, y + BTN_H, edge)
    layer:rect(x + w - 1, y, x + w, y + BTN_H, edge)
end

-- (1.25) the minimized view: a small game window with its frame title (Attainment  WAR99/NIN53), one line of
-- short labels and coloured numbers, and a + button at the right end
local STRIP_PAD = 10
local STRIP_BTN_IN = 6       -- (1.29) the + button further in: some window styles have a thick right border that hid it
local STRIP_TOP = 9          -- the frame's top edge (with the title on it) down to the text
local function build_strip(LH)
    local parts = strip_parts()
    local title = frame_title()
    local w = STRIP_PAD * 2
    for _, p in ipairs(parts) do w = w + tw(p[1]) end
    w = w + 8 + btn_w('+') + STRIP_BTN_IN                 -- room for the + button (and the frame's right border)
    w = math.max(w, wtw(title) + 47 + 20)            -- the title has to fit on the frame
    local h = STRIP_TOP + 3 + BTN_H + 11              -- (1.32) PREMAforge's 17-tall button, 11 below it
    local b = Layer.new()
    local body = Layer.new()
    if hover_key == 'all' then body:rect(6, 4, w - 6, h - 4, 'FFFFFF10') end   -- a little lighter under the mouse
    local x = STRIP_PAD
    for _, p in ipairs(parts) do
        body:text(x, STRIP_TOP + 2, clean(p[1]), p[2])   -- (1.32) 2 lower, level with the taller button
        x = x + tw(p[1])
    end
    -- the + button opens the window (like PREMAforge's and Nexus's small bars); the rest is for dragging and
    -- for the hover box
    local bx = w - STRIP_PAD - STRIP_BTN_IN - btn_w('+')
    local by = STRIP_TOP + 3     -- (1.31) was + 1: the top row of the button (y 10) never showed in game, so it sits lower
    header.x0, header.y0, header.x1, header.y1 = bx - 1, by - 1, bx + btn_w('+') + 1, by + BTN_H + 1
    draw_button(body, bx, by, '+', hover_header)
    hit_rows, body_y0 = {}, 0
    b:window(0, 0, w, h, title)
    b:add(body:out())
    return b:out(), w, h
end

-- the hover box's lines for a row ('all' when collapsed): title, {{label, value, colour}, ...}
local function tip_content(key)
    local session = os.clock() - (session_start or os.clock())
    if key == 'all' then
        local lines = {}
        for _, r in ipairs(point_rows()) do
            local v = r.value
            if r.capped then v = v .. '  capped'
            else
                v = v .. '  ' .. rate_str(r.rate)
            end
            lines[#lines + 1] = {r.label, v, r.capped and CAPPED or (r.stale and DIM or WHITE)}
        end
        if section_on('currency') then
            lines[#lines + 1] = {'Sparks', comma(sparks.current) .. '   Accolades ' .. comma(accolades.current), WHITE}
        end
        if zone_kind == 'abyssea' then
            local tt, tc, grace = abyssea_time()
            if grace then
                lines[#lines + 1] = {'Visitant', tt .. ' left to get Visitant Status', tc}
            else
                lines[#lines + 1] = {'Time', tt:gsub('m$', ' min'), tc}
            end
            for _, key in ipairs(MINI_LIGHTS) do
                local l = LIGHT_BY_FIELD[key]
                local v = tonumber(abyssea[key]) or 0
                local st, aim = light_state(key, v)
            lines[#lines + 1] = {l[1], v .. ' / ' .. l[3] .. (aim and ('  ' .. aim) or ''),
                st == 'over' and RED or (st == 'ok' and GREEN) or (v >= l[3] and CAPPED or l[4]), LIGHT_DOES[key]}
            end
        elseif zone_kind == 'dynamis' and dynamis.seconds_left then
            lines[#lines + 1] = {'Time', hms(dynamis.seconds_left), time_colour(dynamis.seconds_left / 60)}
            local have = {}
            for _, k in ipairs(DYNA_KIS) do if dynamis._KIs[k[1]] then have[#have + 1] = k[1] end end
            lines[#lines + 1] = {'Granules', #have > 0 and table.concat(have, ', ') or 'none yet', WHITE}
        end
        lines[#lines + 1] = {'Session', dur_str(session), DIM}
        return 'Attainment', lines
    end
    if key == 'lights' then                          -- (1.33) the full window's Abyssea section
        local lines = {}
        local tt, tc, grace = abyssea_time()
        if grace then lines[#lines + 1] = {'Visitant', tt .. ' left to get Visitant Status', tc}
        else lines[#lines + 1] = {'Time', tt:gsub('m$', ' min'), tc} end
        for _, k in ipairs(MINI_LIGHTS) do
            local l = LIGHT_BY_FIELD[k]
            local v = tonumber(abyssea[k]) or 0
            local st, aim = light_state(k, v)
            lines[#lines + 1] = {l[1], v .. ' / ' .. l[3] .. (aim and ('  ' .. aim) or ''),
                st == 'over' and RED or (st == 'ok' and GREEN) or (v >= l[3] and CAPPED or l[4]), LIGHT_DOES[k]}
        end
        return 'Abyssea lights', lines
    end
    local r = row_info(key)
    local lines = {}
    -- (1.20) one line, no separate "Progress": EXP / ML read 36,050 / 109,112 EP, Merits / Job Points their
    -- points (12.88 / 30); what's left to the next point is the "Next ..." line below
    local same = (r.need and r.need > 0) and (comma(r.cur) .. ' / ' .. comma(r.need)) == r.value
    lines[#lines + 1] = {'Now', same and (r.value .. ' ' .. r.unit) or r.value, r.vcol}
    if r.capped then
        lines[#lines + 1] = {'', r.capped_msg, RED}
    else
        local rate = (tonumber(r.rate) or 0) > 0 and (comma(r.rate) .. ' ' .. r.unit .. '/hr') or 'no rate yet (needs 2 gains)'
        if r.stale then rate = rate .. string.format(' (no gains for %s)', dur_str(os.clock() - r.last)) end
        lines[#lines + 1] = {'Rate', rate, r.stale and DIM or WHITE}
        if r.need and r.need > 0 then
            local nm = r.next_name:gsub('^%l', string.upper)
            lines[#lines + 1] = {nm, comma(r.need - r.cur) .. ' ' .. r.unit .. ' to go', WHITE}
        end
    end
    lines[#lines + 1] = {'Session', '+' .. comma(r.total or 0) .. ' ' .. r.unit .. ' in ' .. dur_str(session), WHITE}
    if (r.gains or 0) > 0 then
        lines[#lines + 1] = {'Gains', comma(r.gains) .. ', ' .. comma((r.total or 0) / r.gains) .. ' ' .. r.unit .. ' each', WHITE}
    end
    if (tonumber(r.best) or 0) > 0 then
        lines[#lines + 1] = {'Best rate', comma(r.best) .. ' ' .. r.unit .. '/hr', WHITE}
    end
    return r.name, lines
end

---------------------------------------------------------------------------------------------------
-- layout
---------------------------------------------------------------------------------------------------
local PX, PAD_BOTTOM = 10, 10      -- (1.15) tighter: was 14, 14
local GAUGE_H, GAP = 5, 4          -- (1.15) was 7, 6

local ZONE_W = 190      -- (1.21) side layout: the right column's width (more if its text needs it)
local COL_GAP = 16      -- between the columns; the line is drawn in the middle

local function zone_active()
    return (zone_kind == 'dynamis' or zone_kind == 'abyssea') and section_on('zone')
end

-- the Dynamis / Abyssea section between x0 and x1 from y; a rule above it when line. Returns the new y.
local function draw_zone(body, x0, x1, y, LH, line)
    local IW = x1 - x0
    if line then
        body:rect(x0, y + 2, x1, y + 3, LINE)
        y = y + 8
    end
    if zone_kind == 'dynamis' then
        body:title(x0, y + 2, 13, 'Dynamis', WHITE)
        local left = dynamis.seconds_left
        local t = left and hms(left) or '--:--'
        body:text(x1 - tw(t), y, t, left and time_colour(left / 60) or DIM)
        y = y + LH + 3
        if left and (dynamis.time_limit or 0) > 0 then
            body:gauge(x0, y, IW, GAUGE_H, clamp01(left / dynamis.time_limit), time_colour(left / 60))
            y = y + GAUGE_H + GAP
        end
        -- the granules in as many columns as fit (all five across a wide window, wrapped in a narrow one)
        local cellmin = 0
        for _, k in ipairs(DYNA_KIS) do cellmin = math.max(cellmin, 14 + tw(k[2]) + 8) end
        local cols = math.max(1, math.min(#DYNA_KIS, math.floor(IW / cellmin)))
        local cell = math.floor(IW / cols)
        local rows_n = math.ceil(#DYNA_KIS / cols)
        for i, k in ipairs(DYNA_KIS) do
            local x = x0 + ((i - 1) % cols) * cell
            local yy = y + math.floor((i - 1) / cols) * (LH + 2)
            local have = dynamis._KIs[k[1]]
            body:rect(x, yy + 3, x + 10, yy + 13, have and k[3] or 'FFFFFF22')
            body:text(x + 14, yy, k[2], have and WHITE or FAINT)
        end
        y = y + rows_n * (LH + 2)
        if dynamis.loaded_inside then
            body:text(x0, y, 'Loaded in Dynamis: timer may be short', FAINT)
            y = y + LH
        end
    elseif zone_kind == 'abyssea' then
        body:title(x0, y + 2, 13, 'Abyssea', WHITE)
        local tt, tc, grace = abyssea_time()
        local t = (grace and 'Get Visitant ' or 'Time ') .. tt
        body:text(x1 - tw(t), y, t, tc)
        y = y + LH + 4
        local colw = math.floor((IW - 12) / 2)
        for i, l in ipairs(LIGHTS) do
            local col = (i - 1) % 2
            local x = x0 + col * (colw + 12)
            local v = tonumber(abyssea[l[2]]) or 0
            body:text(x, y, l[1], DIM)
            local vs = tostring(v)
            local st = light_state(l[2], v)
            local vc = st == 'over' and RED or (st == 'ok' and GREEN) or (v >= l[3] and CAPPED or WHITE)
            body:text(x + colw - tw(vs), y, vs, vc)
            body:gauge(x, y + LH, colw, GAUGE_H, clamp01(v / l[3]), l[4])
            -- (1.34) a tick on the gauge at each end of the target
            local lo, hi = light_target(l[2])
            for _, m in ipairs({lo or -1, hi or -1}) do
                if m > 0 and m < l[3] then
                    local tx = x + math.floor(colw * m / l[3] + 0.5)
                    body:rect(tx, y + LH - 1, tx + 1, y + LH + GAUGE_H + 1, st == 'over' and RED or WHITE)
                end
            end
            if col == 1 or i == #LIGHTS then y = y + LH + GAUGE_H + 3 end
        end
    end
    return y
end

-- the right column's width for the side layout: ZONE_W, or wider when its heading line needs it
local function zone_width()
    local t
    if zone_kind == 'dynamis' then
        t = dynamis.seconds_left and hms(dynamis.seconds_left) or '--:--'
    else
        local tt, _, grace = abyssea_time()
        t = (grace and 'Get Visitant ' or 'Time ') .. tt
    end
    return math.max(ZONE_W, tw(t) + 80)   -- 80: room for the section's name in the serif
end

local function build()
    local LH = math.max(16, math.min(24, tonumber(S().spacing) or 16))
    if S().collapsed then return build_strip(LH) end   -- (1.22) minimized: the strip
    local collapsed = false
    local rows = point_rows()

    -- width: the setting, or wider if the text needs it
    local label_w = 0
    for _, r in ipairs(rows) do label_w = math.max(label_w, tw(r.label)) end
    label_w = label_w + 10
    -- (1.21) side layout: the Dynamis / Abyssea section in a column on the right, a line between
    local side = not collapsed and zone_active() and tostring(S().zone_layout) == 'side'
    local zone_w = side and zone_width() or 0
    local extra = side and (COL_GAP + zone_w) or 0
    local w = width_override or math.max(200, tonumber(S().width) or 300)
    local need_left = 0
    for _, r in ipairs(rows) do
        need_left = math.max(need_left, PX * 2 + label_w + tw(r.value) + 16 + tw(r.right))
    end
    if side then
        if section_on('currency') then
            need_left = math.max(need_left, PX * 2 + tw('Sparks ' .. comma(sparks.current)) + 12 + tw('Accolades ' .. comma(accolades.current)))
        end
        w = math.max(w, need_left + extra)
    else
        w = math.max(w, need_left)
    end
    local title = frame_title()
    w = math.max(w, wtw(title) + 47 + 20)       -- the title has to fit on the frame
    local R = w - PX - extra                     -- the rows' right edge (the left column's, in the side layout)
    local IW = R - PX

    local b = Layer.new()
    local body = Layer.new()
    hit_rows = {}
    body_y0 = nil
    -- (1.30) everything starts FULL_DROP lower, so the - button sits inside the corner instead of on the frame
    local FULL_DROP = 13        -- (1.32) 13: PREMAforge's button is taller
    local y = math.max(6, math.min(40, tonumber(S().top) or 16)) + FULL_DROP
    local y_top = y

    -- (1.24) the - button in the top-left corner, always shown: it minimizes to the strip
    local bx, by = PX - 1, 7
    header.x0, header.y0, header.x1, header.y1 = bx - 1, by - 1, bx + btn_w('-') + 1, by + BTN_H + 1
    draw_button(body, bx, by, '-', hover_header)

    do
        -- the point gauges
        for _, r in ipairs(rows) do
            local y0 = y
            if hover_key == r.key then body:rect(PX - 4, y - 1, R + 4, y + LH + 1 + GAUGE_H + 3, 'FFFFFF10') end
            body:text(PX, y, clean(r.label), DIM)
            body:text(PX + label_w, y, clean(r.value), r.vcol)
            body:text(R - tw(r.right), y, clean(r.right), r.rcol)
            body:gauge(PX, y + LH + 1, IW, GAUGE_H, clamp01(r.frac), r.tint)
            y = y + LH + 1 + GAUGE_H + GAP
            hit_rows[#hit_rows + 1] = {y0 - 2, y - 2, r.key}
        end

        -- sparks and accolades
        if section_on('currency') then
            if #rows > 0 then y = y + 2 end
            local a, bv = 'Sparks ', comma(sparks.current)
            body:text(PX, y, a, DIM)
            body:text(PX + tw(a), y, bv, sparks.current >= sparks.maximum and CAPPED or WHITE)
            local c, d = 'Accolades ', comma(accolades.current)
            body:text(R - tw(d), y, d, accolades.current >= accolades.maximum and CAPPED or WHITE)
            body:text(R - tw(d) - tw(c), y, c, DIM)
            y = y + LH + 2
        end

        -- Dynamis / Abyssea: under the rows, or (side layout) in a column of its own on the right
        if zone_active() then
            if side then
                local zx0, zx1 = R + COL_GAP, w - PX
                local zy = draw_zone(body, zx0, zx1, y_top, LH, false)
                if zone_kind == 'abyssea' then hit_rows[#hit_rows + 1] = {y_top - 2, zy, 'lights', R + 1, w} end
                local yb = math.max(y, zy)
                local mx = R + math.floor(COL_GAP / 2)
                body:rect(mx, y_top - 2, mx + 1, yb - GAP, LINE)
                y = yb
            else
                local zy0 = y
                y = draw_zone(body, PX, R, y, LH, true)
                if zone_kind == 'abyssea' then hit_rows[#hit_rows + 1] = {zy0, y, 'lights'} end
            end
        end
    end

    local h = y + PAD_BOTTOM - GAP
    b:window(0, 0, w, h, title)
    b:add(body:out())
    return b:out(), w, h
end

---------------------------------------------------------------------------------------------------
-- the hover box: a second game window next to the mouse
---------------------------------------------------------------------------------------------------
local function build_tip(key)
    local LH = math.max(17, math.min(24, tonumber(S().spacing) or 16))   -- a pixel between the lines here
    local title, lines = tip_content(key)
    local labw, valw, notew = 0, 0, 0
    for _, l in ipairs(lines) do
        labw = math.max(labw, tw(l[1]))
        if l[4] then                                   -- (1.33) a line with a note (a light's effect):
            valw = math.max(valw, tw(l[2]))            -- its value lines up with the other notes' values
            notew = math.max(notew, tw(l[4]))
        end
    end
    if notew > 0 then valw = valw + 12 end
    local widest = valw + notew
    for _, l in ipairs(lines) do
        if not l[4] then widest = math.max(widest, tw(l[2])) end
    end
    if labw > 0 then labw = labw + 12 end
    local w = math.max(PX * 2 + labw + widest, PX * 2 + tw(title) + 24, 160)
    local h = 10 + LH + 6 + #lines * LH + 10
    local b = Layer.new()
    b:window(0, 0, w, h, '', true)
    local y = 10
    b:title(PX, y + 2, 13, clean(title), GOLD)
    y = y + LH + 6
    for _, l in ipairs(lines) do
        if l[1] ~= '' then b:text(PX, y, clean(l[1]), DIM) end
        b:text(PX + labw, y, clean(l[2]), l[3] or WHITE)
        if l[4] then b:text(PX + labw + valw, y, clean(l[4]), DIM) end
        y = y + LH
    end
    return b:out(), w, h
end

local function remove_tip()
    if nui and tip_sent then nui.layer(TIP_ID) end
    tip_sent = nil
end

local function place_tip()
    if not tip_sent then return end
    local x, y = mouse_ux + 16, mouse_uy + 18
    if x + tip_w > screen_w then x = mouse_ux - tip_w - 8 end
    if y + tip_h > screen_h then y = screen_h - tip_h end
    x, y = math.max(0, x), math.max(0, y)
    nui.layer_pos(TIP_ID, math.floor(x + 0.5), math.floor(y + 0.5))
end

local function render_tip()
    if not hover_key or (drag and drag.moved) or tostring(S().hover) == 'off' then
        remove_tip()
        return
    end
    local text, w, h = build_tip(hover_key)
    tip_w, tip_h = w, h
    if text ~= tip_sent then
        if not nui.layer(TIP_ID, TIP_Z, text) then return end
        tip_sent = text
    end
    place_tip()
end

---------------------------------------------------------------------------------------------------
-- visibility, position, drawing
---------------------------------------------------------------------------------------------------
function M.shown()
    if not M.active or user_hidden or zoning or cutscene or not S().visible then return false end
    -- (1.35) docked to a host (GearLens) that says it's hidden (//gl hide, zoning, a cutscene...): hide with it.
    -- Only while its messages are fresh (20 s; we say hello again after 12 s of silence), so a host that went away
    -- without saying bye can't hide us for good.
    if host and host.name == S().dock.to and not host.shown and host.w > 0 and os.clock() - host.seen < 20 then return false end
    local info = windower.ffxi.get_info()
    return info.logged_in and windower.ffxi.get_player() ~= nil
end

local function clamp_pos()
    win.x = math.max(0, math.min(win.x, screen_w - math.min(win.w, screen_w)))
    win.y = math.max(0, math.min(win.y, screen_h - math.min(win.h, screen_h)))
end

local function save_pos()
    S().pos.x = math.floor(win.x + 0.5)
    S().pos.y = math.floor(win.y + 0.5)
    config.save(settings)
end

-- Another addon's popup over this window (GearLens's hover box), in window pixels, or nil.
-- nui draws each addon's layers in the order the addons joined it, not by z, so a popup from an addon that
-- joined first would be drawn under this window. Instead the window is drawn without that rectangle: the
-- same layer sent up to four times (layers 1-4), each clipped to a strip around the popup.
local cover = nil
local MAX_PIECES = 4
local sent = {}        -- layer id -> the text it holds

-- the strips of the window (local units) not under the popup; {{0, 0, w, h}} when nothing covers it
local function pieces()
    local w, h = win.w, win.h
    if not cover then return {{0, 0, w, h}} end
    local cx0, cy0 = cover.x / f - win.x, cover.y / f - win.y
    local cx1, cy1 = cx0 + cover.w / f, cy0 + cover.h / f
    if cx1 <= 0 or cy1 <= 0 or cx0 >= w or cy0 >= h then return {{0, 0, w, h}} end
    local out = {}
    local my0, my1 = math.max(cy0, 0), math.min(cy1, h)
    if cy0 > 0 then out[#out + 1] = {0, 0, w, cy0} end
    if cy1 < h then out[#out + 1] = {0, cy1, w, h} end
    if cx0 > 0 then out[#out + 1] = {0, my0, cx0, my1} end
    if cx1 < w then out[#out + 1] = {cx1, my0, w, my1} end
    return out
end

local function place()
    if not last_text then return end
    local x, y = math.floor(win.x + 0.5), math.floor(win.y + 0.5)
    local ps = pieces()
    local whole = not cover or (#ps == 1 and ps[1][1] == 0 and ps[1][2] == 0 and ps[1][3] == win.w and ps[1][4] == win.h)
    for i = 1, MAX_PIECES do
        local p = ps[i]
        if p then
            if sent[i] ~= last_text then
                local n, err = nui.layer(i, LAYER_Z, last_text)
                if not n then say('nui refused the window: ' .. tostring(err)) return end
                sent[i] = last_text
            end
            if whole then
                nui.layer_pos(i, x, y)
            else
                nui.layer_pos(i, x, y, math.floor(p[1]), math.floor(p[2]), math.ceil(p[3]), math.ceil(p[4]))
            end
        elseif sent[i] then
            nui.layer(i)
            sent[i] = nil
        end
    end
    last_x, last_y = x, y
end

-- (1.10) our frame title sits on the top edge, over the host's panel when docked below it, and the host may draw
-- after us (nui goes by the order addons joined it). Ask the host to leave a hole there: window pixels.
local cover_sent = nil
local my_slot = nil        -- (1.10) our place in nui's draw order (lowest slot is drawn first)
local function send_title_cover(on)
    -- drawn after the host (a higher slot), our title is on top anyway: no gap needed
    if on and host and host.slot and my_slot and my_slot > host.slot then on = false end
    if on and M.nexus_on and M.nexus_on() then on = false end   -- (1.19) Nexus draws the lower window on top
    -- only a host that said it understands 'cover' (an older GearLens would answer it in chat)
    if not (host and host.cover_ok) and not cover_sent then return end
    local msg = '0 0 0 0'
    if on and host and host.cover_ok then
        local title = frame_title()
        local tw_ = wtw(title)
        local right = win.w - 47
        local x0, y0 = win.x + right - tw_ - 3, win.y - 14
        msg = string.format('%d %d %d %d', math.floor(x0 * f), math.floor(y0 * f),
            math.ceil((tw_ + 6) * f), math.ceil(15 * f))
    end
    if msg == cover_sent or (msg == '0 0 0 0' and not cover_sent) then return end
    cover_sent = msg ~= '0 0 0 0' and msg or nil
    local h = (host and host.name) or S().dock.to
    if HOSTS[h] then windower.send_command(HOSTS[h] .. ' dock cover att ' .. msg) end
end

local function remove_layer()
    if nui then
        for i = 1, MAX_PIECES do if sent[i] then nui.layer(i) end end
    end
    sent = {}
    last_text, last_x, last_y = nil, nil, nil
    remove_tip()
    send_title_cover(false)
end

---------------------------------------------------------------------------------------------------
-- docking
---------------------------------------------------------------------------------------------------
local function D() return S().dock end

local function host_ok()
    return host and host.shown and host.w > 0 and host.h > 0 and os.clock() - host.seen < 12
end

-- the side we're docked on (or snapping to while dragging), if the host is there
local function dock_side()
    if drag and drag.moved then return drag.snap end
    local d = D()
    if d.to ~= '' and host_ok() and host.name == d.to then return d.side end
    return nil
end

-- where the window goes on that side of the host (units), for a window w x h
local function dock_xy(side, w, h)
    local hx, hy, hw, hh = host.x / f, host.y / f, host.w / f, host.h / f
    local gap = tonumber(D().gap) or 0
    if side == 'top' then return hx, hy - h - gap
    elseif side == 'bottom' then return hx, hy + hh + gap
    elseif side == 'left' then return hx - w - gap, hy
    else return hx + hw + gap, hy end
end

local function say_hello()
    local d = D()
    local target = d.to ~= '' and d.to or 'gearlens'
    local cmd = HOSTS[target]
    if cmd then windower.send_command(cmd .. ' dock hello att') end
end

function M.render()
    if not M.active or not xp then return end
    if not M.shown() then remove_layer() return end
    local side = dock_side()
    width_override = nil
    if side and (side == 'top' or side == 'bottom') and tostring(D().match_width) ~= 'off' then
        width_override = math.max(150, math.floor(host.w / f + 0.5))
    end
    local text, w, h = build()
    win.w, win.h = w, h
    if side then win.x, win.y = dock_xy(side, w, h) end
    clamp_pos()
    last_text = text
    place()
    render_tip()
    send_title_cover(side ~= nil and tostring(D().title_hole) ~= 'off')
end

-- screen pixels per UI unit for the current settings. (1.15) With crisp on (the default) it's snapped to a whole
-- number: the game's body font is a pixel bitmap drawn without smoothing, so at 1.7 some of its pixels come out
-- two screen pixels wide and some one, which reads as uneven, smeared text. At 2 every pixel doubles evenly.
local function compute_f(crisp)
    local ws = windower.get_windower_settings()
    local xres = ws.x_res or ws.ui_x_res
    local sc = S().scale
    local base
    if sc == 'ui' or sc == nil or sc == '' then
        base = (ws.ui_x_res and ws.ui_x_res > 0) and xres / ws.ui_x_res or 1
    elseif sc == 'one' then
        base = 1
    else
        base = tonumber(sc) or 1
    end
    local size = math.max(50, math.min(200, tonumber(S().size) or 100))
    local v = math.max(0.25, math.min(4, base * size / 100))
    if crisp then v = math.max(1, math.floor(v + 0.5)) end
    return v
end

local function crisp_on() return tostring(S().crisp) ~= 'off' end

function M.apply_scale()
    local ws = windower.get_windower_settings()
    local xres, yres = ws.x_res or ws.ui_x_res, ws.y_res or ws.ui_y_res
    f = compute_f(crisp_on())
    screen_w, screen_h = xres / f, yres / f
    if nui then nui.screen(xres, yres, true, f) end
end

function M.scale_now() return f end

-- change the scale and keep the window where it is on screen (positions are in scaled units)
function M.rescale()
    local old = f
    M.apply_scale()
    if M.active and old ~= f then
        win.x, win.y = win.x * old / f, win.y * old / f
        clamp_pos()
        save_pos()
    end
    M.render()
end

-- settings saved by older versions
local function migrate()
    local s = S()
    if (tonumber(s.rev) or 1) < 2 then
        -- 1.3: default width 300 -> 260 and size 85%; keep a saved spot where it was on screen
        if tonumber(s.width) == 300 then s.width = 260 end
        local k = 100 / math.max(50, math.min(200, tonumber(s.size) or 100))
        if (tonumber(s.pos.x) or -1) >= 0 and (tonumber(s.pos.y) or -1) >= 0 then
            s.pos.x, s.pos.y = math.floor(s.pos.x * k + 0.5), math.floor(s.pos.y * k + 0.5)
        end
        s.rev = 2
        config.save(settings)
    end
    if (tonumber(s.rev) or 1) < 3 then
        -- 1.15: crisp (whole-number) scale and a tighter layout; keep a saved spot where it was on screen
        local old_f, new_f = compute_f(false), compute_f(crisp_on())
        if (tonumber(s.pos.x) or -1) >= 0 and (tonumber(s.pos.y) or -1) >= 0 and old_f ~= new_f then
            s.pos.x = math.floor(s.pos.x * old_f / new_f + 0.5)
            s.pos.y = math.floor(s.pos.y * old_f / new_f + 0.5)
        end
        if tonumber(s.width) == 260 then s.width = 220 end
        if tonumber(s.spacing) == 17 then s.spacing = 16 end
        if tonumber(s.top) == 18 then s.top = 16 end
        s.rev = 3
        config.save(settings)
    end
end

local function initial_pos()
    local p = S().pos
    if (tonumber(p.x) or -1) < 0 or (tonumber(p.y) or -1) < 0 then
        -- first run: start where the old text box was (screen pixels -> UI units)
        local tb = settings.text_box_settings.pos
        win.x, win.y = (tonumber(tb.x) or 0) / f, (tonumber(tb.y) or 0) / f
    else
        win.x, win.y = p.x, p.y
    end
end

local function started(rejoin)
    M.active, M.mode, M.message = true, 'nui', ''
    local okst, st = pcall(nui.status)
    my_slot = okst and type(st) == 'table' and tonumber(st.slot) or nil
    local m = nui.metrics()
    moji = m and m.moji
    wtitle_adv = m and m.wtitle
    local wt = nui.wtread()
    if wt then nui.wintype(wt) end
    if not rejoin then
        initial_pos()
        hello_until = os.clock() + 60
        hello_next = os.clock() + 2
    end
    M.render()
end

local function try_start(rejoin)
    local ok, msg, retry_ms = nui.start()
    if ok then started(rejoin) return true end
    M.message = tostring(msg)
    if retry_ms then
        M.mode = 'waiting'
        wait_started = wait_started or os.clock()
        retry_at = os.clock() + math.max(5, retry_ms / 1000)
        return 'retry'
    end
    M.mode = 'failed'
    return false
end

-- returns true (drawing), 'retry' (waiting for the hook) or false, why
---------------------------------------------------------------------------------------------------
-- (1.10) draw order: nui draws addons lowest slot first, and one that joins takes the lowest free slot.
-- Docked to a host that's drawn after us, we leave, the host leaves and joins again (taking the lower slot),
-- and we join after it, so we're drawn on top and our title isn't covered. Both windows blink once.
---------------------------------------------------------------------------------------------------
local reorder = {pending = false, deadline = 0, next_try = 0}

local function maybe_reorder()
    if not M.active or reorder.pending or tostring(S().dock.on_top) == 'off' then return end
    if M.nexus_on and M.nexus_on() then return end   -- (1.19) Nexus orders the windows
    local d = S().dock
    if d.to == '' or not host or host.name ~= d.to or not host.reorder_ok or not host.slot or host.slot < 0 then return end
    if not my_slot or my_slot > host.slot then return end
    local now = os.clock()
    if now < reorder.next_try then return end
    reorder.pending, reorder.deadline, reorder.next_try = true, now + 4, now + 30
    remove_layer()
    pcall(nui.stop)
    M.active, M.mode = false, 'reorder'
    windower.send_command(HOSTS[host.name] .. ' dock reorder att')
end

local function rejoin()
    reorder.pending = false
    wait_started = nil
    local r = try_start(true)
    if r == false then M.mode = 'failed' end
end

-- //att dock reordered <name>: the host has joined again; our turn
function M.reordered(name)
    if reorder.pending and HOSTS[name] then
        if host then host.slot = -1 end   -- below us now; its next message says where exactly
        rejoin()
    end
end

function M.load()
    package.cpath = windower.addon_path:gsub('\\', '/') .. 'libs/?.dll;' .. package.cpath
    local ok, mod = pcall(require, '_attainment')
    if not ok or type(mod) ~= 'table' then
        M.mode, M.message = 'failed', 'libs/_attainment.dll is missing or did not load'
        return false, M.message
    end
    nui = mod
    migrate()
    M.apply_scale()
    local r = try_start()
    return r, M.message
end

-- every frame. Returns 'fallback' once nui has given up, so the addon can switch to text.
function M.tick()
    local now = os.clock()
    if M.mode == 'reorder' then
        if now >= reorder.deadline then rejoin() end   -- no answer: join again anyway
        return
    end
    if M.mode == 'waiting' then
        if now >= retry_at then
            local r = try_start()
            if r == false then return 'fallback' end
            if r == 'retry' and now - wait_started > 60 then
                M.mode = 'failed'
                M.message = 'nui could not find the game\'s renderer after 60 s: ' .. M.message
                return 'fallback'
            end
        end
        return
    end
    if not M.active then return end
    -- docking: say hello to the host while docked and not hearing from it, and for a minute after loading.
    -- (1.17) Only when it's really silent: a hidden panel (a cutscene) still sends its heartbeat, so that's no
    -- reason to call. Every 10 s for the first minute of silence, then once a minute.
    local heard = host and (now - host.seen) < 12
    if heard then
        hello_tries = 0
    elseif now >= hello_next and (D().to ~= '' or now < hello_until) then
        hello_tries = hello_tries + 1
        hello_next = now + (hello_tries < 6 and 10 or 60)
        say_hello()
    end
    if now >= wt_next then
        wt_next = now + 3
        local wt = nui.wtread()
        if wt then nui.wintype(wt) end
    end
    if now >= cutscene_next then
        cutscene_next = now + 0.25
        local was = cutscene
        local p = windower.ffxi.get_player()
        cutscene = S().hide_in_cutscene and p ~= nil and p.status == 4
        if was ~= cutscene then M.render() end
    end
end

function M.set_zoning(z)
    zoning = z and true or false
    if M.active then M.render() end
end

function M.set_hidden(h)
    user_hidden = h and true or false
    if M.active then M.render() end
end

function M.visible() return M.shown() end

function M.stop()
    if host then pcall(windower.send_command, HOSTS[host.name] .. ' dock bye att') end
    if nui then
        pcall(nui.stop)
    end
    M.active = false
end

function M.status_lines()
    local lines = {'window: ' .. M.mode .. (M.message ~= '' and (' (' .. M.message .. ')') or '')}
    if nui then
        local ok, st = pcall(nui.status)
        if ok and type(st) == 'table' then
            lines[#lines + 1] = string.format('nui %s: %s, hook %s', tostring(nui.version and nui.version() or '?'),
                st.running and 'running' or ('not running: ' .. tostring(st.message)), tostring(st.hook_state or st.hook))
            if st.describe then lines[#lines + 1] = tostring(st.describe) end
        end
    end
    lines[#lines + 1] = string.format('scale %.2f, window at %d,%d, %dx%d%s', f, math.floor(win.x + 0.5), math.floor(win.y + 0.5), math.floor(win.w), math.floor(win.h),
        S().locked and ', locked' or '')
    return lines
end

function M.set_pos(x, y)
    win.x, win.y = x, y
    clamp_pos()
    save_pos()
    M.render()
end

---------------------------------------------------------------------------------------------------
-- mouse: drag anywhere; the - / + button minimizes / opens
---------------------------------------------------------------------------------------------------
local function in_header(ux, uy)   -- on the - / + button
    local lx, ly = ux - win.x, uy - win.y
    return lx >= header.x0 and lx < header.x1 and ly >= header.y0 and ly < header.y1
end

function M.mouse(t, x, y)
    if not M.active or not M.shown() then
        drag = nil
        return false
    end
    local ux, uy = x / f, y / f
    local inside = ux >= win.x and ux < win.x + win.w and uy >= win.y and uy < win.y + win.h

    if t == 0 then                                   -- move
        if drag then
            local dx, dy = ux - drag.mx, uy - drag.my
            if not drag.moved and not S().locked and (math.abs(dx) > 3 or math.abs(dy) > 3) then drag.moved = true end
            if drag.moved then
                win.x, win.y = drag.wx + dx, drag.wy + dy
                -- near an edge of the host's panel? snap to it (the window is laid out as docked)
                local snap = nil
                if host_ok() and tostring(D().snap) ~= 'off' then
                    local hx, hy, hw, hh = host.x / f, host.y / f, host.w / f, host.h / f
                    local x0, y0, x1, y1 = win.x, win.y, win.x + win.w, win.y + win.h
                    local over_x = x0 < hx + hw and x1 > hx
                    local over_y = y0 < hy + hh and y1 > hy
                    if over_x and math.abs(y1 - hy) < SNAP then snap = 'top'
                    elseif over_x and math.abs(y0 - (hy + hh)) < SNAP then snap = 'bottom'
                    elseif over_y and math.abs(x1 - hx) < SNAP then snap = 'left'
                    elseif over_y and math.abs(x0 - (hx + hw)) < SNAP then snap = 'right' end
                end
                if snap or drag.snap then
                    drag.snap = snap
                    M.render()
                else
                    clamp_pos()
                    place()
                end
            end
            return true
        end
        local h = inside and in_header(ux, uy) or false
        local key = nil
        if inside and not h then
            local ly = uy - win.y
            if S().collapsed then
                if body_y0 and ly >= body_y0 then key = 'all' end
            else
                local lx = ux - win.x
                for _, hr in ipairs(hit_rows) do
                    if ly >= hr[1] and ly < hr[2] and (not hr[4] or (lx >= hr[4] and lx < hr[5])) then key = hr[3] end
                end
            end
        end
        mouse_ux, mouse_uy = ux, uy
        if h ~= hover_header or key ~= hover_key then
            hover_header, hover_key = h, key
            M.render()
        elseif hover_key then
            place_tip()
        end
        return false
    elseif t == 1 then                               -- left down
        if inside then
            drag = {mx = ux, my = uy, wx = win.x, wy = win.y}
            if hover_key then hover_key = nil; remove_tip() end
            if not host_ok() then say_hello() end   -- so snapping works if GearLens loaded after us
            return true
        end
    elseif t == 2 then                               -- left up
        if drag then
            local d = drag
            drag = nil
            if d.moved then
                local dk = D()
                if d.snap then
                    dk.to, dk.side = host.name, d.snap
                    reorder.next_try = 0
                elseif dk.to ~= '' then
                    dk.to = ''          -- pulled away: undocked
                end
                save_pos()
                M.render()
            elseif in_header(ux, uy) then   -- (1.24) only the button: - minimizes, + opens
                M.toggle_collapsed()
            end
            return true
        end
    elseif (t == 4 or t == 5) and inside then         -- right button: keep it off the game
        return true
    end
    return false
end

-- //att dock host <name> x y w h shown: the host's panel moved, resized, hid or showed (or a heartbeat)
function M.dock_host_msg(name, x, y, w, h, shown, caps)
    if not HOSTS[name] then return end
    x, y, w, h = tonumber(x), tonumber(y), tonumber(w), tonumber(h)
    if not (x and y and w and h) then return end
    local was = host_ok()
    host = {name = name, x = x, y = y, w = w, h = h, shown = tostring(shown) == '1', seen = os.clock(),
        -- what the host understands besides hello / bye ('cover' = leave a hole for our title); older hosts send nothing
        cover_ok = tostring(caps or ''):find('cover', 1, true) ~= nil,
        reorder_ok = tostring(caps or ''):find('reorder', 1, true) ~= nil,
        slot = tonumber(tostring(caps or ''):match('slot=(%-?%d+)'))}
    if w <= 0 or h <= 0 then host, cover = nil, nil end   -- the host unloaded: stay where we are
    local d = D()
    if d.to == name and (host_ok() or was) and not (drag and drag.moved) then M.render() end
    maybe_reorder()
end

-- //att dock tip <name> x y w h: the host's popup (hover box) in window pixels, all 0 when it closed
function M.dock_tip_msg(name, x, y, w, h)
    if not HOSTS[name] then return end
    x, y, w, h = tonumber(x), tonumber(y), tonumber(w), tonumber(h)
    if x and y and w and h and w > 0 and h > 0 and tostring(S().dock.under_popups) ~= 'off' then
        cover = {x = x, y = y, w = w, h = h}
    else
        cover = nil
    end
    if M.active and last_text then place() end
end

function M.dock(to, side)
    local d = D()
    if to then
        d.to = to
        if side then d.side = side end
        reorder.next_try = 0
        say_hello()
    else
        d.to = ''
        save_pos()
    end
    config.save(settings)
    M.render()
end

function M.dock_status()
    local d = D()
    local s
    if d.to == '' then s = 'not docked'
    else
        local st = host_ok() and '' or (host and not host.shown and ', GearLens is hidden right now' or ', waiting to hear from it')
        s = 'docked to ' .. d.to .. ' (' .. d.side .. ')' .. st
    end
    return s .. string.format('; snapping %s, match width %s, gap %s', tostring(d.snap), tostring(d.match_width), tostring(d.gap))
end

-- (1.14) another character's settings were loaded (logging in): its spot, size, docking and rows
function M.settings_changed(hidden)
    if not M.active then return end
    migrate()
    M.apply_scale()
    initial_pos()
    user_hidden = hidden and true or false
    if S().dock.to ~= '' then say_hello() end
    M.render()
end

-- (1.19) for nexus_client.lua: our nui module while drawing, and our windows in window pixels
function M.nui_module() return M.active and nui or nil end

function M.nexus_rects(box)
    if not M.active or not M.shown() or not last_text then return {} end
    local out = {box(win.x, win.y, win.w, win.h, f)}
    if tip_sent then
        local x, y = mouse_ux + 16, mouse_uy + 18
        if x + tip_w > screen_w then x = mouse_ux - tip_w - 8 end
        if y + tip_h > screen_h then y = screen_h - tip_h end
        out[#out + 1] = box(math.max(0, x), math.max(0, y), tip_w, tip_h, f, true)
    end
    return out
end

-- (1.19) Nexus started / stopped deciding the draw order
local nexus_on = false
function M.set_nexus(on)
    nexus_on = on and true or false
    if M.active then M.render() end
end
function M.nexus_on() return nexus_on end

function M.toggle_collapsed(v)
    if v == nil then v = not S().collapsed end
    S().collapsed = v
    config.save(settings)
    M.render()
end

return M
