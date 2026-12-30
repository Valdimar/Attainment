--Copyright © 2014, Byrthnoth
--All rights reserved.

--Redistribution and use in source and binary forms, with or without
--modification, are permitted provided that the following conditions are met:

--    * Redistributions of source code must retain the above copyright
--      notice, this list of conditions and the following disclaimer.
--    * Redistributions in binary form must reproduce the above copyright
--      notice, this list of conditions and the following disclaimer in the
--      documentation and/or other materials provided with the distribution.
--    * Neither the name of <addon name> nor the
--      names of its contributors may be used to endorse or promote products
--      derived from this software without specific prior written permission.

--THIS SOFTWARE IS PROVIDED BY THE COPYRIGHT HOLDERS AND CONTRIBUTORS "AS IS" AND
--ANY EXPRESS OR IMPLIED WARRANTIES, INCLUDING, BUT NOT LIMITED TO, THE IMPLIED
--WARRANTIES OF MERCHANTABILITY AND FITNESS FOR A PARTICULAR PURPOSE ARE
--DISCLAIMED. IN NO EVENT SHALL <your name> BE LIABLE FOR ANY
--DIRECT, INDIRECT, INCIDENTAL, SPECIAL, EXEMPLARY, OR CONSEQUENTIAL DAMAGES
--(INCLUDING, BUT NOT LIMITED TO, PROCUREMENT OF SUBSTITUTE GOODS OR SERVICES;
--LOSS OF USE, DATA, OR PROFITS; OR BUSINESS INTERRUPTION) HOWEVER CAUSED AND
--ON ANY THEORY OF LIABILITY, WHETHER IN CONTRACT, STRICT LIABILITY, OR TORT
--(INCLUDING NEGLIGENCE OR OTHERWISE) ARISING IN ANY WAY OUT OF THE USE OF THIS
--SOFTWARE, EVEN IF ADVISED OF THE POSSIBILITY OF SUCH DAMAGE.

texts = require('texts')
config = require('config')
require('sets')
res = require('resources')
require('statics')
messages = require('message_ids')
packets = require('packets')
require('pack')
require('chat')

_addon.name = 'Attainment'
_addon.author = 'Valdimar (from PointWatch by Byrth)'
_addon.version = '1.35'
_addon.commands = {'att', 'attainment'}

-- (1.26) Says in chat when a newer version is on GitHub (once per load; see update_check.lua)
require('update_check').start({
    name    = 'Attainment',
    version = _addon.version,
    url     = 'https://raw.githubusercontent.com/Valdimar/Attainment/main/attainment.lua',
    page    = 'github.com/Valdimar/Attainment',
})

-- First load: bring over PointWatch's settings (text box spots, strings) if there are any.
do
    local mine = windower.addon_path..'data/settings.xml'
    local theirs = windower.addon_path..'../pointwatch/data/settings.xml'
    if not windower.file_exists(mine) and windower.file_exists(theirs) then
        local fin = io.open(theirs, 'rb')
        if fin then
            local body = fin:read('*a')
            fin:close()
            windower.create_dir(windower.addon_path..'data')
            local fout = io.open(mine, 'wb')
            if fout then
                fout:write(body)
                fout:close()
                windower.add_to_chat(207, 'Attainment: copied your settings from PointWatch (its folder is unchanged).')
            end
        end
    end
end

settings = config.load('data\\settings.xml',default_settings)
-- (1.14) settings are per character: when they're reloaded for another character (logging in), the nui window
-- picks up that character's spot, size, docking and rows too
config.register(settings, function(...)
    initialize(...)
    user_hidden = not settings.nui.visible
    if ui and display == 'nui' then ui.settings_changed(user_hidden) end
end)

ui = require('ui_nui')

-- (1.19) Nexus (//nx) manages the draw order of Valdimar's nui addons; nexus_client.lua finds it on nui's bus and
-- tells it where our windows are. While Nexus orders the windows, Attainment's own GearLens reorder (leaving and
-- rejoining nui) and the title gap in GearLens are switched off: Nexus draws the lower window on top itself.
local nexus = require('nexus_client')
nexus.setup{
    nui = function() return ui.nui_module() end,
    rects = function() return ui.nexus_rects(nexus.box) end,
    state = function() return {shown = ui.visible(), locked = settings.nui.locked and true or false} end,
    verbs = {show = 'show', hide = 'hide', toggle = 'toggle', lock = 'lock on', unlock = 'unlock'},
    on_active = function(on) ui.set_nexus(on) end,
}

box = texts.new('${current_string}',settings.text_box_settings,settings)
box.current_string = ''

-- display: 'nui' (the game's windows) or 'text' (the original text box)
display = 'text'
user_hidden = not settings.nui.visible

local function att_say(msg) windower.add_to_chat(207, 'Attainment: '..msg) end

function use_text_box(why)
    display = 'text'
    if why then att_say(why..' Using the plain text box (//att ui for details).') end
    if not user_hidden and not zoning_bool then box:show() end
end

-- (1.7) zoning: hidden from the moment we leave (the zone-out request 0x00D, the server's 0x00B, or the
-- character vanishing while the next zone loads) until 3 s after the new zone (0x00A) with the character back
zone_release_at = nil          -- when the new zone (0x00A) arrived
local vanish_next = 0
local seen_gone, present_since = false, nil

function set_zoning(z)
    z = z and true or nil
    if z == zoning_bool then return end
    zoning_bool = z
    if z then
        zone_release_at, seen_gone, present_since = nil, false, nil
        box:hide()
    elseif display == 'text' and not user_hidden then
        box:show()
    end
    ui.set_zoning(z)
end

local function me_present()
    return windower.ffxi.get_mob_by_target('me') ~= nil
end

local function zoning_tick()
    local now = os.clock()
    if now < vanish_next then return end
    vanish_next = now + 0.25
    if not windower.ffxi.get_info().logged_in then return end
    if zoning_bool then
        if not me_present() then
            seen_gone, present_since = true, nil
        else
            present_since = present_since or now
            -- back for 3 s, counted from the later of the character coming back and the new zone (0x00A)
            local from = math.max(present_since, zone_release_at or 0)
            if (seen_gone or zone_release_at) and now - from >= 3 then set_zoning(false) end
        end
    elseif not me_present() then
        set_zoning(true)
        seen_gone = true
    end
end

-- (1.9) capacity / job points for the main job, from a parsed 0x063 (order 5). The job comes from the last 0x061,
-- not get_player(): right after a job change the game can send this before Windower has the new job, which read
-- the old job's points (or nothing at all, which stopped the display). 0x061 reads the packet again if it was early.
last_jp_packet = nil
function read_job_points(p)
    local rj = last_main_job and res.jobs[last_main_job]
    local job = rj and (rj.english or rj.en)
    if not job then
        local player = windower.ffxi.get_player()
        job = player and player.main_job_full
    end
    if not job then return end
    local c, j = p[job..' Capacity Points'], p[job..' Job Points']
    if tonumber(c) and tonumber(j) then
        cp.current = c
        cp.number_of_job_points = j
    end
end

-- (1.7) forget the rates (a job change)
function clear_rates()
    for _,t in ipairs({xp.registry, cp.registry, ep.registry}) do
        for k in pairs(t) do t[k] = nil end
    end
    xp.rate, cp.rate, ep.rate = 0, 0, 0
end

function display_visible()
    if display == 'nui' then return ui.visible() end
    return box:visible()
end

if settings.nui.ui == 'text' then
    use_text_box()
else
    local r, why = ui.load()
    if r == true or r == 'retry' then
        display = 'nui'
        box:hide()
        ui.set_hidden(user_hidden)
    else
        use_text_box(why..'.')
    end
end

granule_KIs = res.key_items:en(function(x) return x:endswith('granules of time') end):map(function(ki)
    return {
        id=ki.id,
        type=math.floor(ki.id/0x200),
        offset=ki.id%0x200,
        name=ki.en:match('%w+'):ucfirst(),
    }
end)

packet_initiators = L{0x02A,0x055,0x061,0x063,0x110}
packet_handlers = {
    [0x029] = function(org) -- Action Message, used in Abyssea for xp
        local p = packets.parse('incoming',org)
        exp_msg(p['Param 1'],p['Message'])
    end,
    [0x02A] = function(org) -- Resting message
        local p = packets.parse('incoming',org)
        local zone = 'z'..windower.ffxi.get_info().zone

        if messages[zone] then
            local msg = bit.band(p['Message ID'], 16383)
            for i,v in pairs(messages[zone]) do
                if tonumber(v) and v + messages[zone].offset == msg then
                    -- print(p['Param 1'],p['Param 2'],p['Param 3'],p['Param 4']) -- DEBUGGING STATEMENT -------------------------
                    if zone_message_functions[i] then
                        zone_message_functions[i](p['Param 1'],p['Param 2'],p['Param 3'],p['Param 4'])
                    end
                    if i:contains("visitant_status_") then
                        abyssea.update_time = os.clock()
                        abyssea.grace_until = nil   -- (1.14) the real time is known now
                    end
                end
            end
        end
    end,
    [0x02D] = function(org)
        local p = packets.parse('incoming',org)
        exp_msg(p['Param 1'],p['Message'])
    end,
    [0x055] = function(org)
        local p = packets.parse('incoming',org)
        --print(p['Type'],p['Key item available'], p['Key item available']:byte(1),p['Key item available']:byte(2))
        for _,ki in pairs(granule_KIs) do
            if p['Type'] == ki.type then
                local byte = p['Key item available']:byte(math.floor(ki.offset/8)+1)
                local flag = bit.band(bit.rshift(byte, ki.offset % 8), 1)
                --print('byte', byte, 'offset', ki.offset % 8, 'flag', flag)
                if flag == 1 then
                    dynamis._KIs[ki.name] = true
                    if dynamis_map[dynamis.zone] then
                        dynamis.time_limit = 3600
                        for KI,TE in pairs(dynamis_map[dynamis.zone]) do
                            if dynamis._KIs[KI] then
                                dynamis.time_limit = dynamis.time_limit + TE*60
                            end
                        end
                        update_box()
                    end
                end
            end
        end
    end,
    [0x061] = function(org)
        local p = packets.parse('incoming',org)
        -- (1.7) a new main job: the rates so far were earned on the old one
        local job_changed = last_main_job and last_main_job ~= p['Main Job']
        if job_changed then clear_rates() end
        last_main_job = p['Main Job']
        -- (1.9) the job points may have come in before this packet: read them again for the new job
        if job_changed and last_jp_packet then read_job_points(last_jp_packet) end
        xp.current = p['Current EXP']
        xp.tnl = p['Required EXP']
        xp.job = res.jobs[p['Main Job']].name
        xp.job_abbr = res.jobs[p['Main Job']].name_short
        xp.job_level = p['Main Job Level']
        xp.sub_job = res.jobs[p['Sub Job']].name
        xp.sub_job_abbr = res.jobs[p['Sub Job']].name_short
        xp.sub_job_level = p['Sub Job Level']
        accolades.current = p['Unity Points']
        ep.current = p['Current Exemplar Points']
        ep.tnml = p['Required Exemplar Points']
        ep.master_level = tnml[p['Required Exemplar Points']] or ep.master_level or 0
        ep.synced_master_level = p['Master Level']
    end,
    [0x063] = function(org)
        local p = packets.parse('incoming',org)
        if p['Order'] == 2 then
            lp.current = p['Limit Points']
            lp.number_of_merits = p['Merit Points']
            lp.maximum_merits = p['Max Merit Points']
        elseif p['Order'] == 5 then
            last_jp_packet = p
            read_job_points(p)
        end
    end,
    [0x110] = function(org)
        local p = packets.parse('incoming',org)
        sparks.current = p['Sparks Total']
    end,
    [0xB] = function(org)   -- the server sends us out of the zone
        set_zoning(true)
    end,
    [0xA] = function(org)   -- the new zone: show again 3 s after it loads (and the character is back)
        zone_release_at = os.clock()
    end,
}

initialize()
-- (1.34) a reload within 10 minutes keeps this session's totals, rates and Abyssea / Dynamis state
local session = require('session')
if session.restore() then att_say('kept this session from before the reload.') end

windower.register_event('incoming chunk',function(id,org,modi,is_injected,is_blocked)
    if is_injected or is_blocked then return end
    local handler = packet_handlers[id]
    if handler then
        handler(org,modi)
    end
end)

windower.register_event('zone change',function(new,old)
    local old_kind = zone_kind_of(old)
    zone_kind = zone_kind_of(new)
    dynamis.loaded_inside = nil
    dynamis._KIs = {}
    if zone_kind == 'abyssea' and old_kind ~= 'abyssea' then
        -- (1.7) lights are lost when you leave Abyssea, so a new visit starts at 0
        for _,k in ipairs({'amber','azure','ruby','pearlescent','ebon','silvery','golden'}) do abyssea[k] = 0 end
    end
    if zone_kind == 'dynamis' then
        dynamis.entry_time = os.clock()
        abyssea.update_time = 0
        abyssea.time_remaining = 0
        dynamis.time_limit = 3600
        dynamis.zone = new
        cur_func = compile_string('dynamis')
    elseif zone_kind == 'abyssea' then
        abyssea.update_time = os.clock()
        abyssea.time_remaining = 5
        -- (1.14) on entry you have 5 minutes to get Visitant Status before you're sent out; counted to the second
        -- until the game's first visitant message gives the real time
        abyssea.grace_until = os.clock() + 300
        dynamis.entry_time = 0
        dynamis.time_limit = 0
        dynamis.zone = 0
        cur_func = compile_string('abyssea')
    else
        abyssea.update_time = 0
        abyssea.time_remaining = 0
        dynamis.entry_time = 0
        dynamis.time_limit = 0
        dynamis.zone = 0
        cur_func = compile_string('default')
    end
end)

local help_lines = {
    'Attainment commands (//att):',
    '  show / hide / toggle - the window',
    '  min - minimize to a small strip, or open it again (same as the - / + buttons)',
    '  roe [show|hide] - the Sparks / Accolades line',
    '  hover [on|off] - details when the mouse is over a row (or the minimized strip)',
    '  lights [<light> <n|lo-hi|0|off>] | preset | clear - Abyssea light targets (n = at least, 0 = none)',
    '  layout [stack|side] - Dynamis / Abyssea section under the rows, or on the right with a line between',
    '  section <xp|merits|jp|ml|currency|zone> [on|off|auto] - rows in the window',
    '  size <50-200> - window size in percent (default 85; snapped to whole pixels while crisp)',
    '  crisp [on|off] - whole-pixel scale so the game font is sharp (default on)',
    '  width <pixels> - window width (default 220; it grows if text needs it)',
    '  spacing <16-24> - pixels per line (default 16)',
    '  top <6-40> - space above the first row (default 16)',
    '  scale [ui|one|<n>] - window size: like the game\'s windows, 1:1, or a number',
    '  pos <x> <y> - window position (or drag it)',
    '  lock [on|off] / unlock - stop the window from being dragged',
    '  dock gearlens [top|bottom|left|right] / dock off - stick to GearLens (or drag it against GearLens)',
    '  dock width|snap|popups|ontop [on|off], dock gap <n> - match its width / snap when dragged near /',
    '      GearLens\'s hover box on top / drawn on top of GearLens / space between',
    '  ui [text|nui] - how it draws now and nui\'s status / switch (reloads)',
    '  reset - clear the counters and rates',
    '  Text box only: font, size, color, bg_color, bg_transparency, pad, alpha...',
}

local function on_off(word, current)
    word = word and word:lower()
    if word == 'on' or word == 'true' then return true end
    if word == 'off' or word == 'false' then return false end
    return not current
end

windower.register_event('addon command',function(...)
    if nexus.command(...) then return end   -- (1.19) //attainment nexus ack|hello|bye
    local commands = {...}
    local first_cmd = (table.remove(commands,1) or 'help'):lower()
    if first_cmd == 'help' then
        for _,l in ipairs(help_lines) do windower.add_to_chat(207, l) end
    elseif first_cmd == 'show' or first_cmd == 'hide' or first_cmd == 'toggle' then
        if first_cmd == 'toggle' then user_hidden = not user_hidden else user_hidden = first_cmd == 'hide' end
        settings.nui.visible = not user_hidden
        config.save(settings)
        if display == 'nui' then
            ui.set_hidden(user_hidden)
        elseif user_hidden then box:hide() else box:show() end
    elseif first_cmd == 'min' or first_cmd == 'collapse' then
        if display == 'nui' then ui.toggle_collapsed() else att_say('min only works in the nui window.') end
    elseif first_cmd == 'section' then
        local name, val = commands[1] and commands[1]:lower(), commands[2] and commands[2]:lower()
        if not name or settings.nui.sections[name] == nil then
            local t = {}
            for k,v in pairs(settings.nui.sections) do t[#t+1] = k..'='..tostring(v) end
            table.sort(t)
            att_say('sections: '..table.concat(t, ', '))
        else
            if val ~= 'on' and val ~= 'off' and val ~= 'auto' then
                val = tostring(settings.nui.sections[name]) == 'off' and 'on' or 'off'
            end
            settings.nui.sections[name] = val
            config.save(settings)
            att_say(name..' '..val)
            update_box()
        end
    elseif first_cmd == 'width' or first_cmd == 'spacing' or first_cmd == 'top' then
        local n = tonumber(commands[1])
        if not n then
            att_say(first_cmd..' is '..tostring(settings.nui[first_cmd]))
        else
            if first_cmd == 'spacing' then n = math.max(16, math.min(24, n))
            elseif first_cmd == 'top' then n = math.max(6, math.min(40, n))
            else n = math.max(200, math.min(1200, n)) end
            settings.nui[first_cmd] = math.floor(n)
            config.save(settings)
            update_box()
        end
    elseif first_cmd == 'scale' then
        local v = commands[1] and commands[1]:lower()
        if not v then
            att_say('scale is '..tostring(settings.nui.scale))
        elseif v == 'ui' or v == 'one' or tonumber(v) then
            settings.nui.scale = tonumber(v) or v
            config.save(settings)
            ui.rescale()
        else
            att_say('scale ui, scale one, or a number like scale 1.5')
        end
    elseif first_cmd == 'dock' then
        local a, b = commands[1] and commands[1]:lower(), commands[2] and commands[2]:lower()
        local sides = {top = true, bottom = true, left = true, right = true, above = 'top', below = 'bottom'}
        local function side_of(w) local v = sides[w]; return v == true and w or v end
        if a == 'host' then
            -- from a dock host (GearLens): //att dock host <name> x y w h shown
            if display == 'nui' then ui.dock_host_msg(b, commands[3], commands[4], commands[5], commands[6], commands[7], commands[8]) end
            return
        elseif a == 'reordered' then
            -- from a dock host: it has joined nui again, so we can join after it (drawn on top)
            if display == 'nui' then ui.reordered(b) end
            return
        elseif a == 'tip' then
            -- from a dock host: its hover box, //att dock tip <name> x y w h (all 0 = closed)
            if display == 'nui' then ui.dock_tip_msg(b, commands[3], commands[4], commands[5], commands[6]) end
            return
        end
        if display ~= 'nui' then att_say('docking only works in the nui window.') return end
        if not a then
            att_say(ui.dock_status())
        elseif a == 'off' or a == 'undock' then
            ui.dock(nil)
            att_say('undocked; the window stays where it is.')
        elseif a == 'gearlens' or a == 'gl' or side_of(a) then
            local side = side_of(a) or side_of(b) or settings.nui.dock.side
            ui.dock('gearlens', side)
            att_say('docked to the '..side..' of GearLens. Dragging GearLens now drags this window too; drag this one away (or //att dock off) to undock.')
        elseif a == 'width' or a == 'snap' or a == 'popups' or a == 'ontop' then
            local key = ({width = 'match_width', snap = 'snap', popups = 'under_popups', ontop = 'on_top'})[a]
            local cur = tostring(settings.nui.dock[key]) ~= 'off'
            local v = on_off(b, cur)
            settings.nui.dock[key] = v and 'on' or 'off'
            config.save(settings)
            local what = {width = 'match GearLens\'s width ', snap = 'snap when dragged near GearLens ', popups = 'GearLens\'s hover box over this window ',
                ontop = 'drawn on top of GearLens when docked '}
            att_say(what[a]..settings.nui.dock[key]..'.')
            if a == 'popups' and v == false then ui.dock_tip_msg('gearlens', 0, 0, 0, 0) end
            update_box()
        elseif a == 'gap' then
            local n = tonumber(b)
            if not n then att_say('gap is '..tostring(settings.nui.dock.gap)) else
                settings.nui.dock.gap = math.max(-20, math.min(40, math.floor(n)))
                config.save(settings)
                update_box()
            end
        else
            att_say('//att dock gearlens [top|bottom|left|right], //att dock off, //att dock width|snap [on|off], //att dock gap <n>')
        end
    elseif first_cmd == 'layout' then
        local v = commands[1] and commands[1]:lower()
        if v ~= 'stack' and v ~= 'side' then
            v = tostring(settings.nui.zone_layout) == 'side' and 'stack' or 'side'   -- alone: switch
        end
        settings.nui.zone_layout = v
        config.save(settings)
        att_say(v == 'side' and 'Dynamis / Abyssea section on the right, beside the rows.' or 'Dynamis / Abyssea section under the rows.')
        update_box()
    elseif first_cmd == 'hover' then
        local v = on_off(commands[1], tostring(settings.nui.hover) ~= 'off')
        settings.nui.hover = v and 'on' or 'off'
        config.save(settings)
        att_say('hover box '..settings.nui.hover..'.')
        update_box()
    elseif first_cmd == 'lights' then
        -- (1.34) //att lights [<light> <n|lo-hi|0|off>] | preset | clear
        local LIGHT_NAMES = {pearl = 'pearlescent', pearlescent = 'pearlescent', ebon = 'ebon',
            gold = 'golden', golden = 'golden', silver = 'silvery', silvery = 'silvery',
            azure = 'azure', blue = 'azure', ruby = 'ruby', red = 'ruby', amber = 'amber'}
        local ORDER = {'pearlescent', 'ebon', 'golden', 'silvery', 'azure', 'ruby', 'amber'}
        local t = settings.nui.lights
        local a, v = commands[1] and commands[1]:lower(), commands[2] and commands[2]:lower()
        local changed = true
        if a == 'clear' then
            for _, k in ipairs(ORDER) do t[k] = '' end
        elseif a == 'preset' then
            -- BG-Wiki's Attohwa light setup for Empyrean footwear: capped Pearl, 48-64 Amber, no Azure
            for _, k in ipairs(ORDER) do t[k] = '' end
            t.pearlescent, t.amber, t.azure = '230', '48-64', '0'
        elseif a and LIGHT_NAMES[a] then
            local k = LIGHT_NAMES[a]
            if v == nil then
                changed = false
                att_say(k..' target: '..(tostring(t[k] or '') ~= '' and tostring(t[k]) or 'none'))
            elseif v == 'off' or v == 'none' then t[k] = ''
            elseif v:match('^%d+$') or v:match('^%d+%-%d+$') then
                local lo, hi = v:match('^(%d+)%-(%d+)$')
                if lo and tonumber(lo) > tonumber(hi) then v = hi..'-'..lo end
                t[k] = v
            else
                changed = false
                att_say('lights '..a..' <n|lo-hi|0|off>: n = at least n, 0 = keep at none, lo-hi = between.')
            end
        elseif a then
            changed = false
            att_say('lights: pearl, ebon, gold, silver, azure, ruby, amber (or preset / clear).')
        else
            changed = false
        end
        if changed then config.save(settings) end
        if changed or not a then
            local list = {}
            for _, k in ipairs(ORDER) do
                if tostring(t[k] or '') ~= '' then list[#list + 1] = k..' '..tostring(t[k]) end
            end
            att_say('light targets: '..(#list > 0 and table.concat(list, ', ') or 'none (//att lights <light> <n|lo-hi|0|off>, preset, clear)'))
            update_box()
        end
    elseif first_cmd == 'roe' then
        local v = commands[1] and commands[1]:lower()
        local on
        if v == 'show' or v == 'on' then on = true
        elseif v == 'hide' or v == 'off' then on = false
        else on = tostring(settings.nui.sections.currency) == 'off' end   -- alone: flip it
        settings.nui.sections.currency = on and 'on' or 'off'
        config.save(settings)
        att_say('Sparks and Accolades '..(on and 'shown' or 'hidden')..'.')
        update_box()
    elseif first_cmd == 'size' and display == 'nui' then
        local n = tonumber(commands[1])
        local crisp = tostring(settings.nui.crisp) ~= 'off'
        local function scale_note()
            return string.format(' (drawn at %gx%s)', ui.scale_now(), crisp and ', snapped to whole pixels: //att crisp off for any size' or '')
        end
        if not n then
            att_say('size is '..tostring(settings.nui.size)..'%'..scale_note())
        else
            settings.nui.size = math.floor(math.max(50, math.min(200, n)))
            config.save(settings)
            ui.rescale()
            att_say('size '..settings.nui.size..'%'..scale_note())
        end
    elseif first_cmd == 'crisp' and display == 'nui' then
        local v = on_off(commands[1], tostring(settings.nui.crisp) ~= 'off')
        settings.nui.crisp = v and 'on' or 'off'
        config.save(settings)
        ui.rescale()
        att_say(v and string.format('crisp on: drawn at %gx so the game font stays sharp.', ui.scale_now())
            or string.format('crisp off: drawn at %gx, exactly your size setting (text may look uneven).', ui.scale_now()))
    elseif first_cmd == 'lock' or first_cmd == 'unlock' then
        local v
        if first_cmd == 'unlock' then v = false else v = on_off(commands[1], settings.nui.locked) end
        settings.nui.locked = v
        config.save(settings)
        att_say(v and 'window locked: it can\'t be dragged (//att unlock to move it again).' or 'window unlocked: drag it anywhere.')
    elseif first_cmd == 'pos' and display == 'nui' then
        local x, y = tonumber(commands[1]), tonumber(commands[2])
        if x and y then ui.set_pos(x, y) else att_say('pos <x> <y>') end
    elseif first_cmd == 'ui' then
        local v = commands[1] and commands[1]:lower()
        if v == 'text' or v == 'nui' then
            settings.nui.ui = v
            config.save(settings)
            windower.send_command('lua r attainment')
        else
            att_say('drawing with '..(display == 'nui' and 'nui' or 'the text box')..'.')
            for _,l in ipairs(ui.status_lines()) do windower.add_to_chat(207, '  '..l) end
        end
    elseif approved_commands[first_cmd] and #commands >= approved_commands[first_cmd].n then
        local tab = {}
        for i,v in ipairs(commands) do
            tab[i] = tonumber(v) or v
            if i <= approved_commands[first_cmd].n and type(tab[i]) ~= approved_commands[first_cmd].t then
                print('Attainment: texts library command ('..first_cmd..') requires '..approved_commands[first_cmd].n..' '..approved_commands[first_cmd].t..'-type input'..(approved_commands[first_cmd].n > 1 and 's' or ''))
                return
            end
        end
        texts[first_cmd](box,unpack(tab))
        settings.text_box_settings = box.settings()
        config.save(settings)
    elseif first_cmd == 'reload' then
        windower.send_command('lua r attainment')
    elseif first_cmd == 'unload' then
        windower.send_command('lua u attainment')
    elseif first_cmd == 'reset' then
        initialize()
        update_box()
    elseif first_cmd == 'eval' then
        assert(loadstring(table.concat(commands, ' ')))()
    else
        att_say('unknown command "'..first_cmd..'" (//att help)')
    end
end)

windower.register_event('outgoing chunk',function(id)
    if id == 0x00D then set_zoning(true) end   -- (1.7) the zone-out request: hide right away
end)

windower.register_event('prerender',function()
    nexus.tick()   -- (1.19)
    zoning_tick()
    if display == 'nui' then
        if ui.tick() == 'fallback' then
            use_text_box(ui.message..'.')
        end
    end
    if frame_count%30 == 0 and display_visible() then
        update_box()
    end
    frame_count = frame_count + 1
end)

windower.register_event('mouse',function(type, x, y, delta, blocked)
    if blocked or display ~= 'nui' then return end
    return ui.mouse(type, x, y)
end)

windower.register_event('login',function()
    if display == 'nui' then ui.render() end
end)

windower.register_event('logout',function()
    if display == 'nui' then ui.render() end
end)

windower.register_event('unload',function()
    pcall(session.save)   -- (1.34)
    nexus.unload()   -- (1.19)
    ui.stop()
end)

function update_box()
    if not windower.ffxi.get_info().logged_in or not windower.ffxi.get_player() then
        box.current_string = ''
        if display == 'nui' then ui.render() end
        return
    end
    cp.rate = analyze_points_table(cp.registry)
    xp.rate = analyze_points_table(xp.registry)
    ep.rate = analyze_points_table(ep.registry)
    cp.best = math.max(cp.best or 0, cp.rate)
    xp.best = math.max(xp.best or 0, xp.rate)
    ep.best = math.max(ep.best or 0, ep.rate)
    dynamis.seconds_left = nil
    if dynamis.entry_time ~= 0 and dynamis.entry_time+dynamis.time_limit-os.clock() > 0 then
        dynamis.seconds_left = dynamis.entry_time+dynamis.time_limit-os.clock()
        dynamis.time_remaining = os.date('!%H:%M:%S',dynamis.seconds_left)
        dynamis.KIs = X_or_O(dynamis._KIs.Crimson)..X_or_O(dynamis._KIs.Azure)..X_or_O(dynamis._KIs.Amber)..X_or_O(dynamis._KIs.Alabaster)..X_or_O(dynamis._KIs.Obsidian)
    elseif abyssea.update_time ~= 0 then
        local time_less_then = math.floor((os.clock() - abyssea.update_time)/60)
        if time_less_then >= 1 then
            abyssea.time_remaining = math.max(0, abyssea.time_remaining-time_less_then)
            abyssea.update_time = abyssea.update_time + time_less_then*60
        end
    else
        dynamis.time_remaining = 0
        dynamis.KIs = ''
    end

    if display == 'nui' then
        ui.render()
        return
    end

    -- (1.14) a string that fails while running (a misspelt value...) says so once instead of erroring every update
    local ok, err = pcall(cur_func)
    if not ok then
        current_string = ''
        if not string_errors_said.run then
            string_errors_said.run = true
            att_say('a display string in data/settings.xml failed: '..tostring(err))
        end
    end

    if box.current_string ~= current_string then
        box.current_string = current_string
    end
end

function X_or_O(bool)
    if bool then return 'O' else return 'X' end
end

function analyze_points_table(tab)
    local t = os.clock()
    local running_total = 0
    local maximum_timestamp = 29
    for ts,points in pairs(tab) do
        local time_diff = t - ts
        if t - ts > 600 then
            tab[ts] = nil
        else
            running_total = running_total + points
            if time_diff > maximum_timestamp then
                maximum_timestamp = time_diff
            end
        end
    end
    
    local rate
    if maximum_timestamp == 29 then
        rate = 0
    else
        rate = math.floor((running_total/maximum_timestamp)*3600)
    end
    
    return rate
end

zone_message_functions = {
    amber_light = function(p1,p2,p3,p4)
        abyssea.amber = math.min(abyssea.amber + 8,255)
    end,
    azure_light = function(p1,p2,p3,p4)
        abyssea.azure = math.min(abyssea.azure + 8,255)
    end,
    ruby_light = function(p1,p2,p3,p4)
        abyssea.ruby = math.min(abyssea.ruby + 8,255)
    end,
    pearlescent_light = function(p1,p2,p3,p4)
        abyssea.pearlescent = math.min(abyssea.pearlescent + 5,230)
    end,
    ebon_light = function(p1,p2,p3,p4)
        abyssea.ebon = math.min(abyssea.ebon + p1+1,200) -- NM kill = 1, faint = 1, mild = 2, strong = 3
    end,
    silvery_light = function(p1,p2,p3,p4)
        abyssea.silvery = math.min(abyssea.silvery + 5*(p1+1),200) -- faint = 5, mild = 10, strong = 15
    end,
    golden_light = function(p1,p2,p3,p4)
        abyssea.golden = math.min(abyssea.golden + 5*(p1+1),200) -- faint = 5, mild = 10, strong = 15
    end,
    pearl_ebon_gold_silvery = function(p1,p2,p3,p4)
        abyssea.pearlescent = p1
        abyssea.ebon = p2
        abyssea.golden = p3
        abyssea.silvery = p4
    end,
    azure_ruby_amber = function(p1,p2,p3,p4)
        abyssea.azure = p1
        abyssea.ruby = p2
        abyssea.amber = p3
    end,
    visitant_status_gain = function(p1,p2,p3,p4)
        abyssea.time_remaining = p1
    end,
    visitant_status_update = function(p1,p2,p3,p4)
        abyssea.time_remaining = p1
    end,
    visitant_status_wears_off = function(p1,p2,p3,p4)
        abyssea.time_remaining = p1
    end,
    visitant_status_extend = function(p1,p2,p3,p4)
        abyssea.time_remaining = abyssea.time_remaining + p1
    end,
}

function exp_msg(val,msg)
    local t = os.clock()
    if msg == 718 or msg == 735 then
        cp.registry[t] = (cp.registry[t] or 0) + val
        cp.total = cp.total + val
        cp.gains, cp.last_gain = cp.gains + 1, t
        cp.current = cp.current + val
        if cp.current >= cp.tnjp and cp.number_of_job_points ~= cp.maximum_job_points then
            cp.number_of_job_points = math.min(cp.number_of_job_points + math.floor(cp.current/cp.tnjp),cp.maximum_job_points)
            cp.current = cp.current%cp.tnjp
        end
    elseif msg == 8 or msg == 105 then
        xp.registry[t] = (xp.registry[t] or 0) + val
        xp.total = xp.total + val
        xp.gains, xp.last_gain = xp.gains + 1, t
        xp.current = math.min(xp.current + val,55999)
        -- 98 to 99 is 56000 XP, so 55999 is the most you can ever have
        if xp.current > xp.tnl then
            -- I have capped all jobs, but I assume that a 0x61 packet is sent after you
            -- level up, which will update the TNL and make this adjustment meaningless.
            xp.current = xp.current - xp.tnl
        end
    elseif msg == 371 or msg == 372 then
        lp.registry[t] = (lp.registry[t] or 0) + val
        lp.total, lp.gains = lp.total + val, lp.gains + 1
        xp.last_gain = t        -- limit points share XP's rate
        lp.current = lp.current + val
        if lp.current >= lp.tnm and lp.number_of_merits ~= lp.maximum_merits then
            -- Merit Point gained!
            lp.number_of_merits = math.min(lp.number_of_merits + math.floor(lp.current/lp.tnm),lp.maximum_merits)
            lp.current = lp.current%lp.tnm
        else
            -- If a merit point was not gained, 
            lp.current = math.min(lp.current,lp.tnm-1)
        end
    elseif msg == 809 or msg == 810 then
        ep.registry[t] = (ep.registry[t] or 0) + val
        ep.total, ep.gains, ep.last_gain = ep.total + val, ep.gains + 1, t
        ep.current = ep.current + val
        if ep.tnml and ep.tnml > 0 and ep.current >= ep.tnml then
            -- a 0x061 packet follows a Master Level up and corrects this
            ep.current = ep.current - ep.tnml
        end
    end
    update_box()
end

function max_color(str,val,max,r,g,b)
    return val >= max and tostring(str):text_color(r,g,b) or tostring(str) or ""
end
