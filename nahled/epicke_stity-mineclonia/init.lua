local modname = core.get_current_modname()
local storage = core.get_mod_storage()

local mbank_mod = nil
for _, name in ipairs(core.get_modnames()) do
    if core.registered_items[name .. ":mkarta"] then mbank_mod = name break end
end

local function format_cents(c) return string.format("%.2f €", (c or 0) / 100) end

local STITY = {
    {id="zelezny_strazce", nazev="Zelezny strazce",   cena=20000,  wear=90000, ef="odolnost", c1={176,190,197,255}, c2={255,255,255,255}, popis="Odolny zakladni stit (+Resistance)."},
    {id="ohnivy_fenix",    nazev="Ohnivy stit Fenixe",cena=45000,  wear=94000, ef="ohen",     c1={255,87,34,255},   c2={255,235,59,255},  popis="Ohnivzdornost a zapaleni utocnika."},
    {id="ledova_zastita",  nazev="Ledova zastita",    cena=65000,  wear=98000, ef="mraz",     c1={0,229,255,255},   c2={224,247,250,255}, popis="Zpomaleni utocnika pri vykryti rany."},
    {id="trnovy_stit",     nazev="Trnovy stit",       cena=90000,  wear=100000, ef="jed",      c1={56,142,60,255},   c2={174,234,0,255},   popis="Otravi utocnika jedem pri zasahu."},
    {id="vetrny_odrazec",  nazev="Vetrny odrazec",    cena=130000, wear=102000, ef="vitr",     c1={128,222,234,255}, c2={255,255,255,255}, popis="Odhodi utocnika o 15 bloku dozadu."},
    {id="bleskovy_aegis",  nazev="Bleskovy Aegis",    cena=180000, wear=105000, ef="blesk",    c1={255,214,0,255},   c2={41,182,246,255},  popis="Zasahne utocnika bleskem navic."},
    {id="upiri_stit",      nazev="Upiri stit Krve",   cena=240000, wear=108000, ef="vampir",   c1={183,28,28,255},   c2={255,82,82,255},   popis="Vyleci obrance a spusti regeneraci."},
    {id="stinovy_stit",    nazev="Stinovy stit",      cena=310000, wear=110000, ef="stin",     c1={49,27,146,255},   c2={179,136,255,255}, popis="Zneviditelni obrance na 3 sekundy."},
    {id="titanuv_stit",    nazev="Titanuv stit",      cena=420000, wear=115000, ef="titan",    c1={0,150,136,255},   c2={255,215,0,255},   popis="Prida bonusova zlata srdicka."},
    {id="stit_apokalypsy", nazev="Stit Apokalypsy",   cena=650000, wear=900000,ef="apokalypsa",c1={33,33,33,255},   c2={255,23,68,255},   popis="Legendarni stit se vsemi efekty."},
}

local STITY_BY_ID = {}
for _, s in ipairs(STITY) do STITY_BY_ID[s.id] = s end

local function get_shield_price(id)
    return storage:contains("p_" .. id) and storage:get_int("p_" .. id) or STITY_BY_ID[id].cena
end

local base_shield = core.registered_tools["mcl_shields:shield"] or {}

for _, s in ipairs(STITY) do
    local tex = "stit_" .. s.id .. ".png"
    local def = table.copy(base_shield)
    def.description = s.nazev .. "\n" .. s.popis
    def.inventory_image = tex
    def.wield_image = tex
    def.groups = table.copy(base_shield.groups or {shield = 1, weapon = 1, offhand_item = 1})
    def.groups.shield = 1
    def.groups.offhand_item = 1
    def._mcl_uses = s.wear
    def._repair_material = "mcl_core:iron_ingot"

    if not def.on_secondary_use then
        def.on_secondary_use = function(itemstack, user)
            if mcl_potions and mcl_potions.resistance_func and user then
                mcl_potions.resistance_func(user, 1, 2)
            end
            return itemstack
        end
    end

    core.register_tool(modname .. ":" .. s.id, def)
end

core.register_on_punchplayer(function(player, hitter)
    if not player or not hitter then return false end
    local off = player:get_inventory():get_stack("offhand", 1):get_name()
    local main = player:get_wielded_item():get_name()
    local active_name = off:find("^" .. modname .. ":") and off or (main:find("^" .. modname .. ":") and main or nil)
    if not active_name then return false end

    local sid = active_name:gsub("^" .. modname .. ":", ""):gsub("_blocking$", "")
    local s = STITY_BY_ID[sid]
    if not s then return false end

    local inv = player:get_inventory()
    local wear_step = math.max(1, math.floor(65535 / (s.wear or 100000)))
    if off:find("^" .. modname .. ":") then
        local st = inv:get_stack("offhand", 1)
        st:add_wear(wear_step)
        inv:set_stack("offhand", 1, st)
    elseif main:find("^" .. modname .. ":") then
        local st = player:get_wielded_item()
        st:add_wear(wear_step)
        player:set_wielded_item(st)
    end

    local ef = s.ef
    if (ef == "odolnost" or ef == "apokalypsa") and mcl_potions.resistance_func then mcl_potions.resistance_func(player, 1, 4) end
    if (ef == "ohen" or ef == "apokalypsa") and mcl_potions.fire_resistance_func then
        mcl_potions.fire_resistance_func(player, 1, 5)
        hitter:punch(player, 1.0, {full_punch_interval = 1.0, damage_groups = {fleshy = 3}})
    end
    if ef == "mraz" and mcl_potions.slowness_func then mcl_potions.slowness_func(hitter, 2, 4) end
    if ef == "jed" and mcl_potions.poison_func then mcl_potions.poison_func(hitter, 1, 4) end
    if ef == "vitr" or ef == "apokalypsa" then
        local dir = player:get_look_dir()
        hitter:add_velocity({x = dir.x * 16, y = 7, z = dir.z * 16})
        if mcl_potions.slow_falling_func then mcl_potions.slow_falling_func(player, 1, 4) end
    end
    if ef == "blesk" or ef == "apokalypsa" then hitter:punch(player, 1.0, {full_punch_interval = 1.0, damage_groups = {fleshy = 4}}) end
    if ef == "vampir" or ef == "apokalypsa" then
        player:set_hp(math.min(20, player:get_hp() + 2))
        if mcl_potions.regeneration_func then mcl_potions.regeneration_func(player, 1, 4) end
    end
    if ef == "stin" and mcl_potions.invisibility_func then mcl_potions.invisibility_func(player, 1, 3) end
    if ef == "titan" and mcl_potions.absorption_func then mcl_potions.absorption_func(player, 2, 6) end
    return false
end)

local sel_shield = {}
local function show_shield_shop(pn)
    local sid = sel_shield[pn] or STITY[1].id
    local s = STITY_BY_ID[sid]
    local cena = get_shield_price(sid)
    local is_adm = core.check_player_privs(pn, {server = true})
    local bal = (mbank_euro and mbank_euro.get_balance_cents) and format_cents(mbank_euro.get_balance_cents(pn)) or "Neznamy"

    local fs = "size[11,8.5]bgcolor[#161b22;true]box[0,0;10.8,0.85;#00838F]" ..
        "label[0.3,0.2;PRODEJNI AUTOMAT NA STITY (mKarta)]label[6.5,0.2;Zustatek: " .. bal .. "]"
    for i, it in ipairs(STITY) do
        local y = 1.05 + (i - 1) * 0.72
        local lbl = (it.id == sid) and ("> " .. it.nazev .. " <") or (it.nazev .. " (" .. format_cents(get_shield_price(it.id)) .. ")")
        fs = fs .. "button[0.3," .. y .. ";5.4,0.68;sel_" .. it.id .. ";" .. core.formspec_escape(lbl) .. "]"
    end
    fs = fs .. "box[6.0,1.05;4.6,7.1;#1F2633]item_image[7.7,1.3;1.2,1.2;" .. modname .. ":" .. s.id .. "]" ..
        "label[6.2,2.7;" .. core.formspec_escape(s.nazev) .. "]textarea[6.45,3.2;4.1,1.6;;;" .. core.formspec_escape(s.popis) .. "]" ..
        "label[6.2,5.0;Cena: " .. format_cents(cena) .. "]button[6.2,5.6;4.2,1.0;buy_card;Zaplatit mKartou]"
    if is_adm then
        fs = fs .. "field[6.45,7.2;2.2,0.7;np;Cena €;" .. string.format("%.2f", cena / 100) .. "]button[8.6,6.95;1.7,0.75;sp;Ulozit]"
    end
    core.show_formspec(pn, modname .. ":shop", fs)
end

core.register_on_player_receive_fields(function(player, fn, fields)
    if fn ~= modname .. ":shop" then return end
    local pn = player:get_player_name()
    for _, s in ipairs(STITY) do
        if fields["sel_" .. s.id] then sel_shield[pn] = s.id; show_shield_shop(pn); return true end
    end
    local sid = sel_shield[pn] or STITY[1].id
    if fields.sp and core.check_player_privs(pn, {server = true}) then
        local v = tonumber(fields.np)
        if v and v >= 0 then storage:set_int("p_" .. sid, math.floor(v * 100 + 0.5)) end
        show_shield_shop(pn); return true
    end
    if fields.buy_card then
        local inv = player:get_inventory()
        local st = ItemStack(modname .. ":" .. sid)
        if not inv:room_for_item("main", st) then core.chat_send_player(pn, "[Automat] Nemas misto v inventari!"); return true end
        if not mbank_mod or not inv:contains_item("main", mbank_mod .. ":mkarta 1") then core.chat_send_player(pn, "[Automat] Nemas u sebe mKartu!"); return true end
        local ok, msg = mbank_euro.pay_from_account(pn, get_shield_price(sid))
        if not ok then core.chat_send_player(pn, "[Automat] " .. msg); return true end
        inv:add_item("main", st)
        core.chat_send_player(pn, core.colorize("#4CAF50", "[Automat] Zakoupen stit: " .. STITY_BY_ID[sid].nazev .. "!"))
        show_shield_shop(pn); return true
    end
end)

core.register_node(modname .. ":automat_stity", {
    description = "Prodejni automat na stity",
    tiles = {"mcl_core_ironblock.png", "mcl_core_ironblock.png", "stit_automat_side.png", "stit_automat_side.png", "stit_automat_side.png", "stit_automat_front.png"},
    paramtype2 = "facedir", groups = {pickaxey = 1, building_block = 1}, _mcl_hardness = 3,
    on_rightclick = function(_, _, clicker) if clicker and clicker:is_player() then show_shield_shop(clicker:get_player_name()) end end,
})
