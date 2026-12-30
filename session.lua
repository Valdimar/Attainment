-- (1.34) Keep this session's totals, rates and Abyssea / Dynamis state across a reload.
-- Saved on unload to data/session.lua; read back on load when it's the same character and the reload
-- came within KEEP seconds. Counters the game sends again (current points, merits, JP, ML) are not saved.
local M = {}

local KEEP = 600         -- seconds: an older file is ignored (the rates only look back 10 minutes anyway)

local function path() return windower.addon_path .. 'data/session.lua' end

local function ser(v, ind)
    local t = type(v)
    if t == 'number' then return string.format('%.17g', v) end
    if t == 'boolean' then return tostring(v) end
    if t == 'string' then return string.format('%q', v) end
    if t ~= 'table' then return 'nil' end
    ind = ind or ''
    local out, nxt = {'{'}, ind .. '  '
    for k, x in pairs(v) do
        local key = type(k) == 'number' and ('[' .. k .. ']') or ('[' .. string.format('%q', k) .. ']')
        out[#out + 1] = nxt .. key .. ' = ' .. ser(x, nxt) .. ','
    end
    out[#out + 1] = ind .. '}'
    return table.concat(out, '\n')
end

-- a registry {os.clock() stamp = points} as {age, points} pairs
local function reg_out(reg, now)
    local out = {}
    for ts, val in pairs(reg or {}) do
        if now - ts <= 600 then out[#out + 1] = {now - ts, val} end
    end
    return out
end

local function reg_in(reg, list, now, gap)
    for _, e in ipairs(list or {}) do
        local age = (tonumber(e[1]) or 1e9) + gap
        if age <= 600 then
            local ts = now - age
            reg[ts] = (reg[ts] or 0) + (tonumber(e[2]) or 0)
        end
    end
end

local function points_out(p, now)
    return {total = p.total, gains = p.gains, best = p.best,
            last_age = (p.last_gain or 0) > 0 and (now - p.last_gain) or nil,
            reg = p.registry and reg_out(p.registry, now) or nil}
end

local function points_in(p, s, now, gap)
    if type(s) ~= 'table' then return end
    p.total = tonumber(s.total) or p.total
    p.gains = tonumber(s.gains) or p.gains
    p.best = math.max(tonumber(p.best) or 0, tonumber(s.best) or 0)
    if tonumber(s.last_age) then p.last_gain = now - s.last_age - gap end
    if s.reg and p.registry then reg_in(p.registry, s.reg, now, gap) end
end

function M.save()
    local player = windower.ffxi.get_player()
    local info = windower.ffxi.get_info()
    if not player or not info.logged_in then return end
    local now = os.clock()
    local s = {
        saved = os.time(), char = player.name, zone = info.zone,
        session_age = now - (session_start or now),
        xp = points_out(xp, now), cp = points_out(cp, now), ep = points_out(ep, now),
        lp = {total = lp.total, gains = lp.gains},   -- lp shares xp's registry
    }
    if zone_kind == 'abyssea' then
        s.abyssea = {}
        for _, k in ipairs({'amber', 'azure', 'ruby', 'pearlescent', 'ebon', 'silvery', 'golden'}) do
            s.abyssea[k] = abyssea[k]
        end
        s.abyssea.time_remaining = abyssea.time_remaining
        s.abyssea.update_age = (abyssea.update_time or 0) > 0 and (now - abyssea.update_time) or nil
        s.abyssea.grace_left = abyssea.grace_until and (abyssea.grace_until - now) or nil
    elseif zone_kind == 'dynamis' and (dynamis.entry_time or 0) > 0 then
        s.dynamis = {entry_age = now - dynamis.entry_time, time_limit = dynamis.time_limit,
                     KIs = dynamis._KIs, zone = dynamis.zone, loaded_inside = dynamis.loaded_inside}
    end
    local f = io.open(path(), 'w')
    if not f then return end
    f:write('return ', ser(s), '\n')
    f:close()
end

-- returns true when something was restored
function M.restore()
    local player = windower.ffxi.get_player()
    local info = windower.ffxi.get_info()
    if not player or not info.logged_in then return false end
    local chunk = loadfile(path())
    if not chunk then return false end
    local ok, s = pcall(chunk)
    if not ok or type(s) ~= 'table' or s.char ~= player.name then return false end
    local gap = os.time() - (tonumber(s.saved) or 0)
    if gap < 0 or gap > KEEP then return false end
    local now = os.clock()
    session_start = now - (tonumber(s.session_age) or 0) - gap
    points_in(xp, s.xp, now, gap)
    points_in(cp, s.cp, now, gap)
    points_in(ep, s.ep, now, gap)
    if type(s.lp) == 'table' then
        lp.total = tonumber(s.lp.total) or lp.total
        lp.gains = tonumber(s.lp.gains) or lp.gains
    end
    -- the zone's state only if we're still in the same zone
    if s.zone == info.zone and zone_kind == 'abyssea' and type(s.abyssea) == 'table' then
        local a = s.abyssea
        for _, k in ipairs({'amber', 'azure', 'ruby', 'pearlescent', 'ebon', 'silvery', 'golden'}) do
            abyssea[k] = tonumber(a[k]) or 0
        end
        abyssea.time_remaining = tonumber(a.time_remaining) or 0
        if tonumber(a.update_age) then abyssea.update_time = now - a.update_age - gap end
        if tonumber(a.grace_left) then
            local left = a.grace_left - gap
            abyssea.grace_until = left > 0 and (now + left) or nil
        end
    elseif s.zone == info.zone and zone_kind == 'dynamis' and type(s.dynamis) == 'table' then
        local d = s.dynamis
        dynamis.entry_time = now - (tonumber(d.entry_age) or 0) - gap
        dynamis.time_limit = tonumber(d.time_limit) or dynamis.time_limit
        dynamis._KIs = type(d.KIs) == 'table' and d.KIs or {}
        dynamis.zone = d.zone or dynamis.zone
        dynamis.loaded_inside = d.loaded_inside and true or nil
    end
    return true
end

return M
