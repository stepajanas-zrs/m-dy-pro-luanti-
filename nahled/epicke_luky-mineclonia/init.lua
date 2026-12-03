local modname = minetest.get_current_modname()
local storage = minetest.get_mod_storage()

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

-- ==========================================
-- 1. DEFINICE 11 EPICKÝCH LUKŮ (VČETNĚ TELEPORTAČNÍHO)
-- ==========================================

local LUKY = {
    {id = "lesni_luk",      nazev = "Lesní luk",          dmg = 8,  rychlost = 32, cena = 15000,  tex = "epicke_luky_lesni.png",      efekt = "lesni",      aura = "#4CAF50", popis = "Lehký luk, který po výstřelu zrychlí střelce (Swiftness)."},
    {id = "ohnivy_luk",     nazev = "Ohnivý luk Fénixe",  dmg = 11, rychlost = 36, cena = 35000,  tex = "epicke_luky_ohnivy.png",     efekt = "ohen",       aura = "#FF5722", popis = "Zapálí zasažený cíl a udělí dodatečné popálení."},
    {id = "ledovy_luk",     nazev = "Ledový luk Mrazu",   dmg = 11, rychlost = 36, cena = 50000,  tex = "epicke_luky_ledovy.png",     efekt = "mraz",       aura = "#00E5FF", popis = "Zmrazí cíl a zpomalí jeho pohyb (Slowness)."},
    {id = "zmiji_luk",      nazev = "Zmijí luk",          dmg = 12, rychlost = 38, cena = 75000,  tex = "epicke_luky_zmiji.png",      efekt = "jed",        aura = "#76FF03", popis = "Otráví cíl silným jedem (Poison)."},
    {id = "bleskovy_luk",   nazev = "Bleskový luk Bouře", dmg = 14, rychlost = 42, cena = 110000, tex = "epicke_luky_bleskovy.png",   efekt = "blesk",      aura = "#FFEA00", popis = "Zasáhne cíl elektrickým výbojem navíc."},
    {id = "vetrny_luk",     nazev = "Větrný luk",         dmg = 5,  rychlost = 40, cena = 140000, tex = "epicke_luky_vetrny.png",     efekt = "vystrel",    aura = "#A7FFEB", popis = "Vystřelí zasažený cíl o 10 bloků do vzduchu."},
    {id = "krvavy_luk",     nazev = "Krvavý luk Upíra",   dmg = 15, rychlost = 40, cena = 180000, tex = "epicke_luky_krvavy.png",     efekt = "vampir",     aura = "#D50000", popis = "Vyléčí střelci 2 srdíčka a spustí regeneraci."},
    {id = "stinovy_luk",    nazev = "Stínový luk",        dmg = 16, rychlost = 44, cena = 230000, tex = "epicke_luky_stinovy.png",    efekt = "stin",       aura = "#7C4DFF", popis = "Po zásahu zneviditelní střelce (Invisibility)."},
    {id = "teleport_luk",   nazev = "Teleportační luk",   dmg = 10, rychlost = 45, cena = 280000, tex = "epicke_luky_teleport.png",   efekt = "teleport",   aura = "#E040FB", popis = "Okamžitě teleportuje střelce na místo dopadu šípu."},
    {id = "vybusny_luk",    nazev = "Výbušný luk",        dmg = 18, rychlost = 42, cena = 320000, tex = "epicke_luky_vybusny.png",    efekt = "vybuch",     aura = "#FF6D00", popis = "Šíp při dopadu vybuchne a zraní okolní nepřátele."},
    {id = "luk_apokalypsy", nazev = "Luk Apokalypsy",     dmg = 24, rychlost = 52, cena = 500000, tex = "epicke_luky_apokalypsa.png", efekt = "apokalypsa", aura = "#FF1744", popis = "Extrémně rychlá střela kombinující oheň, blesk, explozi i léčení."},
}

local LUKY_BY_ID = {}
for _, l in ipairs(LUKY) do
    LUKY_BY_ID[l.id] = l
end

local ARROW_PACK_PRICE = 5000 -- 50,00 € za 32 šípů

local function get_price(id)
    local key = "price_" .. id
    if storage:contains(key) then
        return storage:get_int(key)
    end
    if id == "magicky_sip_pack" then
        return ARROW_PACK_PRICE
    end
    return LUKY_BY_ID[id].cena
end

local function set_price(id, cents)
    storage:set_int("price_" .. id, math.max(0, math.floor(cents + 0.5)))
end

local function give_potion(name, obj, level, duration)
    if mcl_potions and mcl_potions.give_effect_by_level then
        pcall(function()
            mcl_potions.give_effect_by_level(name, obj, level, duration)
        end)
    end
end

-- ==========================================
-- 2. REGISTRACE MAGICKÉHO ŠÍPU A ENTITA STŘELY
-- ==========================================

minetest.register_craftitem(modname .. ":magicky_sip", {
    description = "Magický šíp\nMunice pro epické luky",
    inventory_image = "epicke_luky_sip.png",
})

minetest.register_craft({
    output = modname .. ":magicky_sip 16",
    recipe = {
        {"mcl_core:diamond"},
        {"mcl_core:stick"},
        {"mcl_mobitems:feather"}
    }
})

local function apply_arrow_hit_effect(efekt, pos, target, shooter)
    if efekt == "teleport" then
        if shooter and shooter:is_player() and pos then
            local old_pos = shooter:get_pos()
            if old_pos then
                minetest.add_particlespawner({
                    amount = 25, time = 0.2,
                    minpos = vector.subtract(old_pos, 0.5), maxpos = vector.add(old_pos, 1.5),
                    texture = "mcl_potions_effect_particle.png^[colorize:#E040FB:220",
                    glow = 14,
                })
            end
            local safe_pos = {x = pos.x, y = pos.y + 0.6, z = pos.z}
            shooter:set_pos(safe_pos)
            give_potion("slow_falling", shooter, 1, 2)
            minetest.add_particlespawner({
                amount = 30, time = 0.3,
                minpos = vector.subtract(safe_pos, 0.6), maxpos = vector.add(safe_pos, 1.6),
                texture = "mcl_potions_effect_particle.png^[colorize:#00E5FF:220",
                glow = 14,
            })
        end
    end

    if efekt == "vybuch" or efekt == "apokalypsa" then
        minetest.add_particlespawner({
            amount = 35, time = 0.25,
            minpos = vector.subtract(pos, 1.2), maxpos = vector.add(pos, 1.2),
            texture = "mcl_potions_effect_particle.png^[colorize:#FF6D00:220",
            glow = 14,
        })
        for _, obj in ipairs(minetest.get_objects_inside_radius(pos, 3.8)) do
            if obj ~= shooter and (obj:is_player() or obj:get_luaentity()) then
                local ent = obj:get_luaentity()
                if not ent or ent.name ~= modname .. ":sip_entita" then
                    obj:punch(shooter or obj, 1.0, {full_punch_interval = 1.0, damage_groups = {fleshy = 7}})
                    obj:add_velocity({x = 0, y = 6, z = 0})
                end
            end
        end
    end

    if not target then return end

    if efekt == "ohen" or efekt == "apokalypsa" then
        minetest.after(1, function()
            if target and target:get_hp() > 0 then
                target:punch(shooter or target, 1.0, {full_punch_interval = 1.0, damage_groups = {fleshy = 4}})
            end
        end)
    end

    if efekt == "mraz" then
        give_potion("slowness", target, 2, 4)
    end

    if efekt == "jed" then
        give_potion("poison", target, 2, 5)
    end

    if efekt == "blesk" or efekt == "apokalypsa" then
        target:punch(shooter or target, 1.0, {full_punch_interval = 1.0, damage_groups = {fleshy = 5}})
    end

    if efekt == "vystrel" then
        target:add_velocity({x = 0, y = 14.2, z = 0})
        give_potion("slow_falling", target, 1, 3)
    end

    if efekt == "vampir" or efekt == "apokalypsa" then
        if shooter and shooter:is_player() then
            shooter:set_hp(math.min(20, shooter:get_hp() + 4))
            give_potion("regeneration", shooter, 2, 4)
        end
    end

    if efekt == "stin" then
        if shooter and shooter:is_player() then
            give_potion("invisibility", shooter, 1, 5)
        end
    end
end

minetest.register_entity(modname .. ":sip_entita", {
    initial_properties = {
        physical = false,
        visual = "sprite",
        visual_size = {x = 0.6, y = 0.6},
        textures = {"epicke_luky_sip.png"},
        glow = 12,
    },
    shooter_name = "",
    dmg = 8,
    efekt = "lesni",
    aura = "#4CAF50",
    timer = 0,

    on_step = function(self, dtime)
        self.timer = self.timer + dtime
        local pos = self.object:get_pos()
        if not pos or self.timer > 6 then
            self.object:remove()
            return
        end

        minetest.add_particle({
            pos = pos,
            expirationtime = 0.25,
            size = 1.8,
            texture = "mcl_potions_effect_particle.png^[colorize:" .. self.aura .. ":200",
            glow = 14,
        })

        local shooter = minetest.get_player_by_name(self.shooter_name)

        -- Kontrola zásahu živého cíle
        for _, obj in ipairs(minetest.get_objects_inside_radius(pos, 1.2)) do
            if obj ~= self.object and obj ~= shooter then
                local ent = obj:get_luaentity()
                if obj:is_player() or (ent and ent.name ~= modname .. ":sip_entita" and ent.health) then
                    if self.dmg > 0 then
                        obj:punch(shooter or self.object, 1.0, {
                            full_punch_interval = 1.0,
                            damage_groups = {fleshy = self.dmg}
                        })
                    end
                    apply_arrow_hit_effect(self.efekt, pos, obj, shooter)
                    self.object:remove()
                    return
                end
            end
        end

        -- Kontrola dopadu do pevného bloku
        local node = minetest.get_node_or_nil(pos)
        if node and minetest.registered_nodes[node.name] and minetest.registered_nodes[node.name].walkable then
            apply_arrow_hit_effect(self.efekt, pos, nil, shooter)
            self.object:remove()
            return
        end
    end,
})

-- ==========================================
-- 3. REGISTRACE LUKŮ A AURY PŘI DRŽENÍ
-- ==========================================

for _, l in ipairs(LUKY) do
    minetest.register_tool(modname .. ":" .. l.id, {
        description = l.nazev .. "\n" ..
            "Poškození: " .. l.dmg .. " HP | Rychlost šípu: " .. l.rychlost .. "\n" ..
            l.popis,
        inventory_image = l.tex,
        on_use = function(itemstack, user, pointed_thing)
            if not user or not user:is_player() then return itemstack end
            local inv = user:get_inventory()
            local is_creative = minetest.is_creative_enabled(user:get_player_name())

            if not is_creative then
                if not inv:contains_item("main", modname .. ":magicky_sip 1") then
                    minetest.chat_send_player(user:get_player_name(), "[Epické luky] Nemáte žádné Magické šípy!")
                    return itemstack
                end
                inv:remove_item("main", modname .. ":magicky_sip 1")
                itemstack:add_wear(120)
            end

            local pos = user:get_pos()
            local dir = user:get_look_dir()
            local spawn_pos = {
                x = pos.x + dir.x * 1.2,
                y = pos.y + 1.5 + dir.y * 1.2,
                z = pos.z + dir.z * 1.2
            }

            local obj = minetest.add_entity(spawn_pos, modname .. ":sip_entita")
            if obj then
                local ent = obj:get_luaentity()
                ent.shooter_name = user:get_player_name()
                ent.dmg = l.dmg
                ent.efekt = l.efekt
                ent.aura = l.aura
                obj:set_velocity({
                    x = dir.x * l.rychlost,
                    y = dir.y * l.rychlost,
                    z = dir.z * l.rychlost
                })
                obj:set_acceleration({x = 0, y = -6.5, z = 0})
            end

            if l.efekt == "lesni" then
                give_potion("swiftness", user, 2, 3)
            end

            return itemstack
        end
    })
end

local aura_timer = 0
minetest.register_globalstep(function(dtime)
    aura_timer = aura_timer + dtime
    if aura_timer < 0.35 then return end
    aura_timer = 0

    for _, player in ipairs(minetest.get_connected_players()) do
        local item = player:get_wielded_item():get_name()
        if item:sub(1, #modname + 1) == modname .. ":" then
            local id = item:sub(#modname + 2)
            local l = LUKY_BY_ID[id]
            if l then
                local pos = player:get_pos()
                minetest.add_particlespawner({
                    amount = 4,
                    time = 0.3,
                    minpos = {x = pos.x - 0.5, y = pos.y + 0.2, z = pos.z - 0.5},
                    maxpos = {x = pos.x + 0.5, y = pos.y + 1.6, z = pos.z + 0.5},
                    minvel = {x = -0.2, y = 0.4, z = -0.2},
                    maxvel = {x = 0.2, y = 1.0, z = 0.2},
                    texture = "mcl_potions_effect_particle.png^[colorize:" .. l.aura .. ":190",
                    glow = 12,
                })
            end
        end
    end
end)

-- ==========================================
-- 4. PRODEJNÍ AUTOMAT NA LUKY (mKarta)
-- ==========================================

local selected_item = {}

local function show_vending_gui(player_name)
    local sel_id = selected_item[player_name] or LUKY[1].id
    local is_admin = minetest.check_player_privs(player_name, {server = true})
    local cena = get_price(sel_id)

    local bal_str = "Neznámý"
    if mbank_euro and mbank_euro.get_balance_cents then
        bal_str = format_cents(mbank_euro.get_balance_cents(player_name))
    end

    local formspec = "size[12.5,9.6]" ..
        "bgcolor[#181c24;true]" ..
        "box[0,0;12.3,0.9;#00695C]" ..
        "label[0.3,0.2;PRODEJNÍ AUTOMAT NA EPICKÉ LUKY (mKarta)]" ..
        "label[7.5,0.2;Zůstatek v mBank: " .. minetest.colorize("#4CAF50", bal_str) .. "]"

    -- 11 luků + 1 balení šípů = 12 tlačítek (2 sloupce po 6)
    local all_entries = {}
    for _, l in ipairs(LUKY) do
        table.insert(all_entries, {id = l.id, nazev = l.nazev})
    end
    table.insert(all_entries, {id = "magicky_sip_pack", nazev = "32x Magický šíp"})

    for i, entry in ipairs(all_entries) do
        local col = (i <= 6) and 0 or 1
        local row = (i <= 6) and (i - 1) or (i - 7)
        local x = 0.3 + (col * 3.9)
        local y = 1.1 + (row * 1.25)
        local p = get_price(entry.id)
        local label = entry.nazev .. "\n(" .. format_cents(p) .. ")"
        if entry.id == sel_id then
            label = "> " .. entry.nazev .. " <\n(" .. format_cents(p) .. ")"
        end
        formspec = formspec ..
            "button[" .. x .. "," .. y .. ";3.7,1.1;vybrat_" .. entry.id .. ";" .. minetest.formspec_escape(label) .. "]"
    end

    local disp_name, disp_tex, disp_stats, disp_desc
    if sel_id == "magicky_sip_pack" then
        disp_name = "32x Magický šíp"
        disp_tex = modname .. ":magicky_sip"
        disp_stats = "Munice pro všechny epické luky"
        disp_desc = "Balení 32 magických šípů nabitých energií."
    else
        local l = LUKY_BY_ID[sel_id]
        disp_name = l.nazev
        disp_tex = modname .. ":" .. l.id
        disp_stats = "Poškození: " .. l.dmg .. " HP | Rychlost: " .. l.rychlost
        disp_desc = l.popis
    end

    formspec = formspec ..
        "box[8.2,1.1;4.0,7.9;#232936]" ..
        "item_image[9.6,1.3;1.2,1.2;" .. disp_tex .. "]" ..
        "label[8.4,2.6;" .. minetest.colorize("#FFEB3B", disp_name) .. "]" ..
        "label[8.4,3.1;" .. minetest.colorize("#4FC3F7", disp_stats) .. "]" ..
        "textarea[8.65,3.7;3.6,1.8;;;" .. minetest.formspec_escape(disp_desc) .. "]" ..
        "label[8.4,5.6;Cena: " .. minetest.colorize("#4CAF50", format_cents(cena)) .. "]" ..
        "button[8.4,6.3;3.6,1.1;koupit_karta;Zaplatit mKartou]"

    if is_admin then
        formspec = formspec ..
            "field[8.7,8.2;2.0,0.8;nova_cena;Cena (EUR);" .. string.format("%.2f", cena / 100) .. "]" ..
            "button[10.6,7.95;1.4,0.8;ulozit_cenu;Uložit]"
    end

    minetest.show_formspec(player_name, modname .. ":automat_gui", formspec)
end

minetest.register_on_player_receive_fields(function(player, formname, fields)
    if formname ~= modname .. ":automat_gui" then return end
    local name = player:get_player_name()
    local inv = player:get_inventory()

    for _, l in ipairs(LUKY) do
        if fields["vybrat_" .. l.id] then
            selected_item[name] = l.id
            show_vending_gui(name)
            return true
        end
    end
    if fields["vybrat_magicky_sip_pack"] then
        selected_item[name] = "magicky_sip_pack"
        show_vending_gui(name)
        return true
    end

    local sel_id = selected_item[name] or LUKY[1].id
    local cena = get_price(sel_id)

    if fields.ulozit_cenu and minetest.check_player_privs(name, {server = true}) then
        local val = tonumber(fields.nova_cena)
        if val and val >= 0 then
            set_price(sel_id, val * 100)
            minetest.chat_send_player(name, "[Automat luků] Nová cena uložena: " .. format_cents(val * 100))
        end
        show_vending_gui(name)
        return true
    end

    if fields.koupit_karta then
        local stack = (sel_id == "magicky_sip_pack")
            and ItemStack(modname .. ":magicky_sip 32")
            or ItemStack(modname .. ":" .. sel_id)

        if not inv:room_for_item("main", stack) then
            minetest.chat_send_player(name, "[Automat luků] Nemáte místo v inventáři!")
            return true
        end
        if not mbank_mod or not inv:contains_item("main", mbank_mod .. ":mkarta 1") then
            minetest.chat_send_player(name, "[Automat luků] Nemáte u sebe platební kartu mBank!")
            return true
        end
        if not mbank_euro or not mbank_euro.pay_from_account then
            minetest.chat_send_player(name, "[Automat luků] Chyba spojení s bankou mBank!")
            return true
        end

        local ok, msg = mbank_euro.pay_from_account(name, cena)
        if not ok then
            minetest.chat_send_player(name, "[Automat luků] " .. msg)
            return true
        end

        inv:add_item("main", stack)
        minetest.chat_send_player(name, "[Automat luků] Nákup dokončen za " .. format_cents(cena) .. "!")
        show_vending_gui(name)
        return true
    end
end)

-- ==========================================
-- 5. BLOK PRODEJNÍHO AUTOMATU
-- ==========================================

minetest.register_node(modname .. ":automat_luky", {
    description = "Prodejní automat na epické luky",
    tiles = {
        "epicke_luky_automat_bok.png",
        "epicke_luky_automat_bok.png",
        "epicke_luky_automat_bok.png",
        "epicke_luky_automat_bok.png",
        "epicke_luky_automat_bok.png",
        "epicke_luky_automat_predek.png"
    },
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
    output = modname .. ":automat_luky",
    recipe = {
        {"mcl_core:iron_ingot", "mcl_core:glass", "mcl_core:iron_ingot"},
        {"mcl_core:iron_ingot", "mcl_bows:bow", "mcl_core:iron_ingot"},
        {"mcl_core:iron_ingot", "mcl_core:emerald", "mcl_core:iron_ingot"}
    }
})
