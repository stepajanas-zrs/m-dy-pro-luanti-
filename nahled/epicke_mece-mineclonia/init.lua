local modname = minetest.get_current_modname()
local storage = minetest.get_mod_storage()

-- Zjištění přesného názvu bankovního modu (kvůli položce mkarta)
local mbank_mod = nil
for _, name in ipairs(minetest.get_modnames()) do
    if minetest.registered_items[name .. ":mkarta"] then
        mbank_mod = name
        break
    end
end

local function format_cents(cents)
    return string.format("%.2f €", (cents or 0) / 100)
end

-- Bezpečné udělení efektu z mcl_potions (funguje na hráče i moby v Mineclonii)
local function give_mcl_potion_effect(effect_name, target, level, duration)
    if not target or not mcl_potions then return end
    if mcl_potions.give_effect_by_level then
        mcl_potions.give_effect_by_level(effect_name, target, level, duration)
    elseif mcl_potions.give_effect then
        mcl_potions.give_effect(effect_name, target, level, duration)
    end
end

-- ==========================================
-- 1. DEFINICE 21 ORIGINÁLNÍCH ZBRANÍ (S mcl_potions EFEKTY)
-- ==========================================

local ZBRANE = {
    {id = "rezavy_nuz",         nazev = "Rezavý nůž",          dmg = 4,  cd = 0.4,  cena = 15000,   tex = "zbrane_rezavy_nuz.png",         aura = "#FF6E40", efekt = "rychlost",   popis = "Rychlý nůž: dodá útočníkovi lehký Swiftness."},
    {id = "dreveny_kyj",        nazev = "Okovaný kyj",         dmg = 6,  cd = 0.9,  cena = 25000,   tex = "zbrane_dreveny_kyj.png",        aura = "#FFC107", efekt = "odhozeni",   popis = "Pomalý kyj, který odhodí nepřítele dozadu."},
    {id = "zlodejska_dyka",     nazev = "Zlodějská dýka",      dmg = 6,  cd = 0.35, cena = 45000,   tex = "zbrane_zlodejska_dyka.png",     aura = "#7C4DFF", efekt = "rychlost2",  popis = "Extrémně rychlá dýka: Swiftness II pro útočníka."},
    {id = "otravene_kopi",      nazev = "Otrávené kopí",       dmg = 7,  cd = 0.8,  cena = 65000,   tex = "zbrane_otravene_kopi.png",      aura = "#00E676", efekt = "jed",        popis = "Udělí cíli efekt Poison z mcl_potions (4s)."},
    {id = "medeny_tesak",       nazev = "Měděný tesák",        dmg = 8,  cd = 0.6,  cena = 80000,   tex = "zbrane_medeny_tesak.png",       aura = "#FF9800", efekt = "slabost",    popis = "Oslabí nepřítele efektem Weakness (3s)."},
    {id = "ledova_savle",       nazev = "Ledová šavle",        dmg = 9,  cd = 0.65, cena = 110000,  tex = "zbrane_ledova_savle.png",       aura = "#00B8D4", efekt = "mraz",       popis = "Zmrazí cíl efektem Slowness II z mcl_potions (4s)."},
    {id = "ohniva_katana",      nazev = "Ohnivá katana",       dmg = 10, cd = 0.55, cena = 145000,  tex = "zbrane_ohniva_katana.png",      aura = "#FF6D00", efekt = "ohen",       popis = "Zapálí cíl a dá útočníkovi Fire Resistance."},
    {id = "valecne_kladivo",    nazev = "Válečné kladivo",     dmg = 13, cd = 1.3,  cena = 170000,  tex = "zbrane_valecne_kladivo.png",    aura = "#90A4AE", efekt = "odhozeni",   popis = "Těžký úder s odhozením a efektem Slowness."},
    {id = "upiri_cepel",        nazev = "Upíří čepel",         dmg = 10, cd = 0.6,  cena = 210000,  tex = "zbrane_upiri_cepel.png",        aura = "#D50000", efekt = "vampir",     popis = "Udělí útočníkovi Regeneration I z mcl_potions."},
    {id = "bleskove_zihadlo",   nazev = "Bleskové žihadlo",    dmg = 11, cd = 0.5,  cena = 250000,  tex = "zbrane_bleskove_zihadlo.png",   aura = "#FFD600", efekt = "blesk",      popis = "Zásah výbojem + Glowing na nepřítele."},
    {id = "stinovec",           nazev = "Stínová čepel",       dmg = 11, cd = 0.45, cena = 290000,  tex = "zbrane_stinovec.png",           aura = "#651FFF", efekt = "stin",       popis = "Skryje útočníka efektem Invisibility (3s)."},
    {id = "ametystove_kyvadlo", nazev = "Amethystové kyvadlo", dmg = 14, cd = 1.1,  cena = 340000,  tex = "zbrane_ametystove_kyvadlo.png", aura = "#D500F9", efekt = "rezonance",  popis = "Tlaková vlna odhodí okolí a udělí Leaping."},
    {id = "krystalovy_mec",     nazev = "Krystalový meč",      dmg = 13, cd = 0.6,  cena = 380000,  tex = "zbrane_krystalovy_mec.png",     aura = "#FF4081", efekt = "sila",       popis = "Nabije útočníka efektem Strength I (3s)."},
    {id = "runova_sekera",      nazev = "Runová sekera",       dmg = 15, cd = 1.0,  cena = 430000,  tex = "zbrane_runova_sekera.png",      aura = "#1DE9B6", efekt = "ohen",       popis = "Runový oheň a Fire Resistance pro útočníka."},
    {id = "jedova_kosa",        nazev = "Smrtící kosa",        dmg = 14, cd = 0.75, cena = 490000,  tex = "zbrane_jedova_kosa.png",        aura = "#64DD17", efekt = "jed2",       popis = "Silný toxin: Poison II + Wither efekt na cíl."},
    {id = "gravitacni_palcat",  nazev = "Gravitační palcát",   dmg = 16, cd = 1.2,  cena = 550000,  tex = "zbrane_gravitacni_palcat.png",  aura = "#7C4DFF", efekt = "levitace",   popis = "Udělí cíli efekt Levitation z mcl_potions (3s)."},
    {id = "slunecni_kopi",      nazev = "Sluneční kopí",       dmg = 16, cd = 0.7,  cena = 620000,  tex = "zbrane_slunecni_kopi.png",      aura = "#FFAB00", efekt = "slunce",     popis = "Oheň na cíl + Night Vision a Glowing."},
    {id = "krvavy_rozparovac",  nazev = "Krvavý rozparovač",   dmg = 17, cd = 0.65, cena = 700000,  tex = "zbrane_krvavy_rozparovac.png",  aura = "#FF1744", efekt = "vampir2",    popis = "Silná Regeneration II + Absorption pro útočníka."},
    {id = "vybusne_kladivo",    nazev = "Výbušné kladivo",     dmg = 18, cd = 1.4,  cena = 820000,  tex = "zbrane_vybusne_kladivo.png",    aura = "#FF3D00", efekt = "vybuch",     popis = "Tlaková exploze a Resistance pro útočníka."},
    {id = "mec_apokalypsy",     nazev = "Meč Apokalypsy",      dmg = 22, cd = 0.6,  cena = 1000000, tex = "zbrane_mec_apokalypsy.png",     aura = "#D500F9", efekt = "apokalypsa", popis = "Strength II, Regeneration II, Wither a blesky."},
    {id = "wind_hammer",        nazev = "Wind Hammer",         dmg = 0,  cd = 0.8,  cena = 2000000, tex = "zbrane_wind_hammer.png",        aura = "#00E5FF", efekt = "wind",       popis = "0 HP poškození, ale vystřelí cíl o 100 bloků nahoru!"},
}

local ZBRANE_BY_ID = {}
for _, z in ipairs(ZBRANE) do
    ZBRANE_BY_ID[z.id] = z
end

local function get_weapon_price(id)
    local key = "price_" .. id
    if storage:contains(key) then
        return storage:get_int(key)
    end
    return ZBRANE_BY_ID[id].cena
end

local function set_weapon_price(id, cents)
    storage:set_int("price_" .. id, math.max(0, math.floor(cents + 0.5)))
end

-- ==========================================
-- 2. BOJOVÉ EFEKTY PŘES mcl_potions + AURA ČÁSTICE
-- ==========================================

local function spawn_aura_burst(pos, hex_color, count)
    minetest.add_particlespawner({
        amount = count or 20,
        time = 0.25,
        minpos = vector.subtract(pos, 0.5),
        maxpos = vector.add(pos, 0.5),
        minvel = {x = -1.5, y = 1.0, z = -1.5},
        maxvel = {x = 1.5, y = 3.5, z = 1.5},
        minexptime = 0.4,
        maxexptime = 0.9,
        minsize = 1.5,
        maxsize = 3.0,
        texture = "mcl_potions_effect_particle.png^[colorize:" .. hex_color .. ":200",
        glow = 14,
    })
end

local function apply_combat_effect(z, target, hitter)
    if not target or not hitter then return end
    local pos = target:get_pos()
    if not pos then return end
    local efekt = z.efekt

    spawn_aura_burst(pos, z.aura, 22)

    if efekt == "rychlost" then
        give_mcl_potion_effect("swiftness", hitter, 1, 3)
    elseif efekt == "rychlost2" then
        give_mcl_potion_effect("swiftness", hitter, 2, 4)
    elseif efekt == "slabost" then
        give_mcl_potion_effect("weakness", target, 1, 3)
    elseif efekt == "jed" then
        give_mcl_potion_effect("poison", target, 1, 4)
    elseif efekt == "jed2" then
        give_mcl_potion_effect("poison", target, 2, 4)
        give_mcl_potion_effect("withering", target, 1, 3)
    elseif efekt == "mraz" then
        give_mcl_potion_effect("slowness", target, 2, 4)
    elseif efekt == "ohen" then
        give_mcl_potion_effect("fire_resistance", hitter, 1, 4)
        minetest.after(1, function()
            if target and target:get_hp() > 0 then
                target:punch(hitter, 1.0, {full_punch_interval = 1.0, damage_groups = {fleshy = 3}})
            end
        end)
    elseif efekt == "odhozeni" then
        local dir = hitter:get_look_dir()
        target:add_velocity({x = dir.x * 12, y = 6, z = dir.z * 12})
        give_mcl_potion_effect("slowness", target, 1, 2)
    elseif efekt == "vampir" then
        give_mcl_potion_effect("regeneration", hitter, 1, 3)
    elseif efekt == "vampir2" then
        give_mcl_potion_effect("regeneration", hitter, 2, 4)
        give_mcl_potion_effect("absorption", hitter, 1, 5)
    elseif efekt == "blesk" then
        give_mcl_potion_effect("glowing", target, 1, 5)
        target:punch(hitter, 1.0, {full_punch_interval = 1.0, damage_groups = {fleshy = 4}})
    elseif efekt == "stin" then
        give_mcl_potion_effect("invisibility", hitter, 1, 3)
        give_mcl_potion_effect("swiftness", hitter, 1, 3)
    elseif efekt == "rezonance" then
        local dir = hitter:get_look_dir()
        target:add_velocity({x = dir.x * 12, y = 6, z = dir.z * 12})
        give_mcl_potion_effect("leaping", hitter, 2, 4)
        for _, obj in ipairs(minetest.get_objects_inside_radius(pos, 4)) do
            if obj ~= hitter and obj ~= target then
                obj:add_velocity({x = dir.x * 8, y = 4, z = dir.z * 8})
            end
        end
    elseif efekt == "sila" then
        give_mcl_potion_effect("strength", hitter, 1, 3)
    elseif efekt == "levitace" then
        give_mcl_potion_effect("levitation", target, 2, 3)
    elseif efekt == "slunce" then
        give_mcl_potion_effect("glowing", target, 1, 6)
        give_mcl_potion_effect("night_vision", hitter, 1, 6)
        minetest.after(1, function()
            if target and target:get_hp() > 0 then
                target:punch(hitter, 1.0, {full_punch_interval = 1.0, damage_groups = {fleshy = 4}})
            end
        end)
    elseif efekt == "vybuch" then
        give_mcl_potion_effect("resistance", hitter, 1, 3)
        for _, obj in ipairs(minetest.get_objects_inside_radius(pos, 3.5)) do
            if obj ~= hitter then
                obj:punch(hitter, 1.0, {full_punch_interval = 1.0, damage_groups = {fleshy = 6}})
                obj:add_velocity({x = 0, y = 7, z = 0})
            end
        end
    elseif efekt == "apokalypsa" then
        give_mcl_potion_effect("strength", hitter, 2, 4)
        give_mcl_potion_effect("regeneration", hitter, 2, 4)
        give_mcl_potion_effect("withering", target, 2, 4)
        target:punch(hitter, 1.0, {full_punch_interval = 1.0, damage_groups = {fleshy = 5}})
    elseif efekt == "wind" then
        local dir = hitter:get_look_dir()
        target:add_velocity({x = dir.x * 4, y = 45.0, z = dir.z * 4})
        give_mcl_potion_effect("slow_falling", hitter, 1, 3)
    end
end

-- Aura částice kolem hráče, když drží zbraň v ruce
local aura_timer = 0
minetest.register_globalstep(function(dtime)
    aura_timer = aura_timer + dtime
    if aura_timer < 0.45 then return end
    aura_timer = 0

    for _, player in ipairs(minetest.get_connected_players()) do
        local wield = player:get_wielded_item():get_name()
        if wield:sub(1, #modname + 1) == modname .. ":" then
            local id = wield:sub(#modname + 2)
            local z = ZBRANE_BY_ID[id]
            if z then
                local pos = player:get_pos()
                minetest.add_particlespawner({
                    amount = 4,
                    time = 0.4,
                    minpos = {x = pos.x - 0.5, y = pos.y + 0.2, z = pos.z - 0.5},
                    maxpos = {x = pos.x + 0.5, y = pos.y + 1.6, z = pos.z + 0.5},
                    minvel = {x = -0.3, y = 0.4, z = -0.3},
                    maxvel = {x = 0.3, y = 1.1, z = 0.3},
                    minexptime = 0.4,
                    maxexptime = 0.8,
                    minsize = 1.2,
                    maxsize = 2.2,
                    texture = "mcl_potions_effect_particle.png^[colorize:" .. z.aura .. ":210",
                    glow = 14,
                })
            end
        end
    end
end)

for _, z in ipairs(ZBRANE) do
    minetest.register_tool(modname .. ":" .. z.id, {
        description = z.nazev .. "\n" ..
            minetest.colorize("#FF5252", "Poškození: " .. z.dmg .. " HP") .. " | " ..
            minetest.colorize("#4FC3F7", "Rychlost: " .. z.cd .. "s") .. "\n" ..
            minetest.colorize("#B0BEC5", z.popis),
        inventory_image = z.tex,
        tool_capabilities = {
            full_punch_interval = z.cd,
            max_drop_level = 1,
            damage_groups = {fleshy = z.dmg},
        },
        on_use = function(itemstack, user, pointed_thing)
            if pointed_thing.type == "object" and pointed_thing.ref then
                local target = pointed_thing.ref
                if z.dmg > 0 then
                    target:punch(user, z.cd, {
                        full_punch_interval = z.cd,
                        damage_groups = {fleshy = z.dmg}
                    })
                end
                apply_combat_effect(z, target, user)
                itemstack:add_wear(150)
            end
            return itemstack
        end
    })
end

-- ==========================================
-- 3. PRODEJNÍ AUTOMAT NA ZBRANĚ (POUZE mKarta)
-- ==========================================

local selected_weapon = {}

local function show_vending_gui(player_name)
    local sel_id = selected_weapon[player_name] or ZBRANE[1].id
    local sel_z = ZBRANE_BY_ID[sel_id]
    local cena = get_weapon_price(sel_id)
    local is_admin = minetest.check_player_privs(player_name, {server = true})

    local bal_str = "Neznámý"
    if mbank_euro and mbank_euro.get_balance_cents then
        bal_str = format_cents(mbank_euro.get_balance_cents(player_name))
    end

    local formspec = "size[13.0,10.2]" ..
        "bgcolor[#181c24;true]" ..
        "box[0,0;12.8,0.9;#B71C1C]" ..
        "label[0.3,0.2;PRODEJNÍ AUTOMAT NA ZBRANĚ (Platba mKartou)]" ..
        "label[7.8,0.2;Zůstatek v mBank: " .. minetest.colorize("#4CAF50", bal_str) .. "]"

    for i, z in ipairs(ZBRANE) do
        local col = (i <= 11) and 0 or 1
        local row = (i <= 11) and (i - 1) or (i - 12)
        local x = 0.3 + (col * 4.0)
        local y = 1.1 + (row * 0.78)
        local p = get_weapon_price(z.id)
        local label = z.nazev .. " (" .. format_cents(p) .. ")"
        if z.id == sel_id then
            label = "> " .. label .. " <"
        end
        formspec = formspec ..
            "button[" .. x .. "," .. y .. ";3.8,0.72;vybrat_" .. z.id .. ";" .. minetest.formspec_escape(label) .. "]"
    end

    formspec = formspec ..
        "box[8.5,1.1;4.2,8.5;#232936]" ..
        "item_image[10.0,1.3;1.2,1.2;" .. modname .. ":" .. sel_z.id .. "]" ..
        "label[8.7,2.6;" .. minetest.colorize("#FFEB3B", sel_z.nazev) .. "]" ..
        "label[8.7,3.1;Poškození: " .. minetest.colorize("#FF5252", sel_z.dmg .. " HP") .. "]" ..
        "label[8.7,3.5;Rychlost útoku: " .. sel_z.cd .. " s]" ..
        "textarea[8.95,4.0;3.8,1.7;;;" .. minetest.formspec_escape(sel_z.popis) .. "]" ..
        "label[8.7,5.8;Cena: " .. minetest.colorize("#4CAF50", format_cents(cena)) .. "]" ..
        "button[8.7,6.5;3.8,1.1;koupit_karta;Zaplatit mKartou]"

    if is_admin then
        formspec = formspec ..
            "field[9.0,8.5;2.1,0.8;nova_cena;Cena (EUR);" .. string.format("%.2f", cena / 100) .. "]" ..
            "button[11.0,8.25;1.4,0.8;ulozit_cenu;Uložit]"
    end

    minetest.show_formspec(player_name, modname .. ":automat_gui", formspec)
end

minetest.register_on_player_receive_fields(function(player, formname, fields)
    if formname ~= modname .. ":automat_gui" then return end
    local name = player:get_player_name()
    local inv = player:get_inventory()

    for _, z in ipairs(ZBRANE) do
        if fields["vybrat_" .. z.id] then
            selected_weapon[name] = z.id
            show_vending_gui(name)
            return true
        end
    end

    local sel_id = selected_weapon[name] or ZBRANE[1].id
    local sel_z = ZBRANE_BY_ID[sel_id]
    local cena = get_weapon_price(sel_id)

    if fields.ulozit_cenu and minetest.check_player_privs(name, {server = true}) then
        local val = tonumber(fields.nova_cena)
        if val and val >= 0 then
            set_weapon_price(sel_id, val * 100)
            minetest.chat_send_player(name, "[Automat] Nová cena pro " .. sel_z.nazev .. ": " .. format_cents(val * 100))
        end
        show_vending_gui(name)
        return true
    end

    if fields.koupit_karta then
        local item_stack = ItemStack(modname .. ":" .. sel_z.id)
        if not inv:room_for_item("main", item_stack) then
            minetest.chat_send_player(name, minetest.colorize("#FF5252", "[Automat] Nemáte místo v inventáři!"))
            return true
        end

        if not mbank_mod or not inv:contains_item("main", mbank_mod .. ":mkarta 1") then
            minetest.chat_send_player(name, minetest.colorize("#FF5252", "[Automat] Nemáte u sebe platební kartu mBank!"))
            return true
        end

        if not mbank_euro or not mbank_euro.pay_from_account then
            minetest.chat_send_player(name, minetest.colorize("#FF5252", "[Automat] Chyba spojení s bankou mBank!"))
            return true
        end

        local ok, msg = mbank_euro.pay_from_account(name, cena)
        if not ok then
            minetest.chat_send_player(name, minetest.colorize("#FF5252", "[Automat] " .. msg))
            return true
        end

        inv:add_item("main", item_stack)
        spawn_aura_burst(player:get_pos(), sel_z.aura, 30)
        minetest.chat_send_player(name, minetest.colorize("#4CAF50", "[Automat] Zakoupena zbraň: " .. sel_z.nazev .. " za " .. format_cents(cena) .. "!"))
        show_vending_gui(name)
        return true
    end
end)

-- ==========================================
-- 4. BLOK AUTOMATU A RECEPT NA VÝROBU
-- ==========================================

minetest.register_node(modname .. ":automat_zbrane", {
    description = "Prodejní automat na zbraně",
    tiles = {
        "zbrane_automat_side.png",
        "zbrane_automat_side.png",
        "zbrane_automat_side.png",
        "zbrane_automat_side.png",
        "zbrane_automat_side.png",
        "zbrane_automat_front.png"
    },
    light_source = 10,
    paramtype2 = "facedir",
    groups = {pickaxey = 1, building_block = 1},
    _mcl_hardness = 3,
    on_rightclick = function(pos, node, clicker)
        if clicker and clicker:is_player() then
            show_vending_gui(clicker:get_player_name())
        end
    end,
})

minetest.register_craft({
    output = modname .. ":automat_zbrane",
    recipe = {
        {"mcl_core:iron_ingot", "mcl_core:glass", "mcl_core:iron_ingot"},
        {"mcl_core:iron_ingot", "mcl_tools:sword_diamond", "mcl_core:iron_ingot"},
        {"mcl_core:iron_ingot", "mcl_core:redstone", "mcl_core:iron_ingot"}
    }
})
