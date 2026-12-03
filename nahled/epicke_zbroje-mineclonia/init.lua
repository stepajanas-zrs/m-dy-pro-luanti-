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

local SADY = {
    {
        id = "stinova",
        nazev = "Stínová zbroj",
        armor = {head = 4, torso = 9, legs = 7, feet = 4},
        toughness = 3.0,
        durability = 2250,
        ceny = {helmet = 30000, chestplate = 60000, leggings = 48000, boots = 30000},
        efekty_kus = {"swiftness"},
        efekty_set = {"swiftness", "invisibility"},
        aura_color = "#AB47BC",
        popis = "Rychlost pohybu a při plné sadě neviditelnost."
    },
    {
        id = "fenix",
        nazev = "Ohnivá zbroj Fénixe",
        armor = {head = 5, torso = 10, legs = 8, feet = 5},
        toughness = 4.0,
        durability = 3300,
        ceny = {helmet = 65000, chestplate = 120000, leggings = 95000, boots = 65000},
        efekty_kus = {"fire_resistance"},
        efekty_set = {"fire_resistance", "strength"},
        aura_color = "#FF9800",
        popis = "Imunita proti ohni a při plné sadě vyšší síla."
    },
    {
        id = "titan",
        nazev = "Ledová zbroj Titánů",
        armor = {head = 6, torso = 11, legs = 9, feet = 6},
        toughness = 5.0,
        durability = 4500,
        ceny = {helmet = 110000, chestplate = 200000, leggings = 160000, boots = 110000},
        efekty_kus = {"water_breathing"},
        efekty_set = {"water_breathing", "resistance"},
        aura_color = "#00E5FF",
        popis = "Dýchání pod vodou a vysoká odolnost vůči poškození."
    },
    {
        id = "boure",
        nazev = "Větrná zbroj Bouře",
        armor = {head = 6, torso = 12, legs = 10, feet = 6},
        toughness = 6.0,
        durability = 5700,
        ceny = {helmet = 190000, chestplate = 350000, leggings = 280000, boots = 190000},
        efekty_kus = {"leaping"},
        efekty_set = {"leaping", "slow_falling"},
        aura_color = "#1DE9B6",
        popis = "Vysoký skok a při plné sadě žádný pádový damage."
    },
    {
        id = "upir",
        nazev = "Krvavá zbroj Upíra",
        armor = {head = 7, torso = 13, legs = 11, feet = 7},
        toughness = 7.0,
        durability = 7200,
        ceny = {helmet = 350000, chestplate = 650000, leggings = 520000, boots = 350000},
        efekty_kus = {"regeneration"},
        efekty_set = {"regeneration", "absorption"},
        aura_color = "#FF1744",
        popis = "Trvalá regenerace životů a bonusová srdíčka."
    },
    {
        id = "apokalypsa",
        nazev = "Zbroj Apokalypsy",
        armor = {head = 9, torso = 16, legs = 13, feet = 8},
        toughness = 10.0,
        durability = 14985,
        ceny = {helmet = 700000, chestplate = 1300000, leggings = 1050000, boots = 700000},
        efekty_kus = {"regeneration", "fire_resistance"},
        efekty_set = {"regeneration", "fire_resistance", "strength", "swiftness", "slow_falling"},
        aura_color = "#FFD700",
        popis = "Legendární zbroj s regenerací, silou, rychlostí, ohnivzdorností a pomalým pádem."
    }
}

local CASTI_NAZVY = {
    helmet = "Helma",
    chestplate = "Kyrys",
    leggings = "Kalhoty",
    boots = "Boty"
}

local POLOZKY_OBCHOD = {}
local POLOZKY_BY_ID = {}

for _, s in ipairs(SADY) do
    mcl_armor.register_set({
        name = s.id,
        description = s.nazev,
        descriptions = {
            head = s.nazev .. " - Helma (" .. s.popis .. ")",
            torso = s.nazev .. " - Kyrys (" .. s.popis .. ")",
            legs = s.nazev .. " - Kalhoty (" .. s.popis .. ")",
            feet = s.nazev .. " - Boty (" .. s.popis .. ")",
        },
        durability = s.durability,
        enchantability = 25,
        points = s.armor,
        toughness = s.toughness,
        textures = {
            head = "epicke_zbroje_inv_helmet_" .. s.id .. ".png",
            torso = "epicke_zbroje_inv_chestplate_" .. s.id .. ".png",
            legs = "epicke_zbroje_inv_leggings_" .. s.id .. ".png",
            feet = "epicke_zbroje_inv_boots_" .. s.id .. ".png",
        },
        layer_textures = {
            layer_1 = "epicke_zbroje_" .. s.id .. "_layer_1.png",
            layer_2 = "epicke_zbroje_" .. s.id .. "_layer_2.png",
        }
    })

    for _, part in ipairs({"helmet", "chestplate", "leggings", "boots"}) do
        local item_id = modname .. ":" .. part .. "_" .. s.id
        local entry = {
            id = part .. "_" .. s.id,
            full_id = item_id,
            nazev = s.nazev .. " - " .. CASTI_NAZVY[part],
            cena = s.ceny[part],
            sada = s.nazev,
            popis = s.popis
        }
        table.insert(POLOZKY_OBCHOD, entry)
        POLOZKY_BY_ID[entry.id] = entry
    end
end

-- Periodicka aplikace mcl_potions efektu a aury podle oblecene zbroje
local timer = 0
minetest.register_globalstep(function(dtime)
    timer = timer + dtime
    if timer < 2.5 then return end
    timer = 0

    for _, player in ipairs(minetest.get_connected_players()) do
        local inv = player:get_inventory()
        if inv then
            local worn_counts = {}
            local active_sada = nil

            for _, s in ipairs(SADY) do
                local count = 0
                for _, part in ipairs({"helmet", "chestplate", "leggings", "boots"}) do
                    local target_name = modname .. ":" .. part .. "_" .. s.id
                    for i = 1, inv:get_size("armor") do
                        if inv:get_stack("armor", i):get_name() == target_name then
                            count = count + 1
                            break
                        end
                    end
                end
                if count > 0 then
                    worn_counts[s.id] = count
                    active_sada = s
                end
            end

            for _, s in ipairs(SADY) do
                local c = worn_counts[s.id] or 0
                if c > 0 and mcl_potions and mcl_potions.give_effect_by_level then
                    local efekty = (c >= 4) and s.efekty_set or s.efekty_kus
                    local level = (c >= 4) and 2 or 1
                    for _, eff in ipairs(efekty) do
                        mcl_potions.give_effect_by_level(eff, player, level, 4)
                    end
                end
            end

            if active_sada then
                local pos = player:get_pos()
                if pos then
                    minetest.add_particlespawner({
                        amount = 6,
                        time = 2.0,
                        minpos = {x = pos.x - 0.5, y = pos.y + 0.2, z = pos.z - 0.5},
                        maxpos = {x = pos.x + 0.5, y = pos.y + 1.8, z = pos.z + 0.5},
                        minvel = {x = -0.2, y = 0.3, z = -0.2},
                        maxvel = {x = 0.2, y = 0.8, z = 0.2},
                        texture = "mcl_potions_effect_particle.png^[colorize:" .. active_sada.aura_color .. ":180",
                        glow = 12,
                    })
                end
            end
        end
    end
end)

-- ==========================================
-- PRODEJNÍ AUTOMAT NA ZBROJE (PLATBA mKARTOU)
-- ==========================================

local function get_price(id)
    local key = "price_" .. id
    if storage:contains(key) then
        return storage:get_int(key)
    end
    return POLOZKY_BY_ID[id].cena
end

local function set_price(id, cents)
    storage:set_int("price_" .. id, math.max(0, math.floor(cents + 0.5)))
end

local selected_item = {}

local function show_armor_gui(player_name)
    local sel_id = selected_item[player_name] or POLOZKY_OBCHOD[1].id
    local sel = POLOZKY_BY_ID[sel_id]
    local cena = get_price(sel_id)
    local is_admin = minetest.check_player_privs(player_name, {server = true})

    local bal_str = "Neznámý"
    if mbank_euro and mbank_euro.get_balance_cents then
        bal_str = format_cents(mbank_euro.get_balance_cents(player_name))
    end

    local formspec = "size[13.5,10.2]" ..
        "bgcolor[#151922;true]" ..
        "box[0,0;13.3,0.9;#1565C0]" ..
        "label[0.3,0.2;PRODEJNÍ AUTOMAT NA EPICKÉ ZBROJE (mKarta)]" ..
        "label[8.5,0.2;Zůstatek v mBank: " .. bal_str .. "]"

    for i, item in ipairs(POLOZKY_OBCHOD) do
        local col = (i <= 12) and 0 or 1
        local row = (i <= 12) and (i - 1) or (i - 13)
        local x = 0.3 + (col * 4.4)
        local y = 1.1 + (row * 0.72)
        local p = get_price(item.id)
        local lbl = item.nazev .. " (" .. format_cents(p) .. ")"
        if item.id == sel_id then
            lbl = "> " .. lbl .. " <"
        end
        formspec = formspec ..
            "button[" .. x .. "," .. y .. ";4.2,0.66;vybrat_" .. item.id .. ";" .. minetest.formspec_escape(lbl) .. "]"
    end

    formspec = formspec ..
        "box[9.2,1.1;4.0,8.5;#1E2430]" ..
        "item_image[10.6,1.3;1.3,1.3;" .. sel.full_id .. "]" ..
        "label[9.4,2.8;" .. minetest.formspec_escape(sel.nazev) .. "]" ..
        "textarea[9.65,3.4;3.6,2.0;;;" .. minetest.formspec_escape(sel.popis) .. "]" ..
        "label[9.4,5.6;Cena: " .. format_cents(cena) .. "]" ..
        "button[9.4,6.3;3.6,1.1;koupit_karta;Zaplatit mKartou]"

    if is_admin then
        formspec = formspec ..
            "field[9.7,8.3;2.0,0.8;nova_cena;Cena (EUR);" .. string.format("%.2f", cena / 100) .. "]" ..
            "button[11.6,8.05;1.4,0.8;ulozit_cenu;Uložit]"
    end

    minetest.show_formspec(player_name, modname .. ":automat_gui", formspec)
end

minetest.register_on_player_receive_fields(function(player, formname, fields)
    if formname ~= modname .. ":automat_gui" then return end
    local name = player:get_player_name()
    local inv = player:get_inventory()

    for _, item in ipairs(POLOZKY_OBCHOD) do
        if fields["vybrat_" .. item.id] then
            selected_item[name] = item.id
            show_armor_gui(name)
            return true
        end
    end

    local sel_id = selected_item[name] or POLOZKY_OBCHOD[1].id
    local sel = POLOZKY_BY_ID[sel_id]
    local cena = get_price(sel_id)

    if fields.ulozit_cenu and minetest.check_player_privs(name, {server = true}) then
        local val = tonumber(fields.nova_cena)
        if val and val >= 0 then
            set_price(sel_id, val * 100)
            minetest.chat_send_player(name, "[Automat Zbroje] Nová cena pro " .. sel.nazev .. ": " .. format_cents(val * 100))
        end
        show_armor_gui(name)
        return true
    end

    if fields.koupit_karta then
        local stack = ItemStack(sel.full_id)
        if not inv:room_for_item("main", stack) then
            minetest.chat_send_player(name, "[Automat Zbroje] Nemáte místo v inventáři!")
            return true
        end
        if not mbank_mod or not inv:contains_item("main", mbank_mod .. ":mkarta 1") then
            minetest.chat_send_player(name, "[Automat Zbroje] Nemáte u sebe platební kartu mBank!")
            return true
        end
        if not mbank_euro or not mbank_euro.pay_from_account then
            minetest.chat_send_player(name, "[Automat Zbroje] Chyba spojení s bankou mBank!")
            return true
        end
        local ok, msg = mbank_euro.pay_from_account(name, cena)
        if not ok then
            minetest.chat_send_player(name, "[Automat Zbroje] " .. msg)
            return true
        end
        inv:add_item("main", stack)
        minetest.chat_send_player(name, "[Automat Zbroje] Zakoupeno: " .. sel.nazev .. " za " .. format_cents(cena) .. "!")
        show_armor_gui(name)
        return true
    end
end)

minetest.register_node(modname .. ":automat_zbroje", {
    description = "Prodejní automat na epické zbroje",
    tiles = {
        "epicke_zbroje_automat_side.png",
        "epicke_zbroje_automat_side.png",
        "epicke_zbroje_automat_side.png",
        "epicke_zbroje_automat_side.png",
        "epicke_zbroje_automat_side.png",
        "epicke_zbroje_automat_front.png"
    },
    paramtype2 = "facedir",
    groups = {pickaxey = 1, building_block = 1},
    _mcl_hardness = 3,
    on_rightclick = function(pos, node, clicker)
        if clicker and clicker:is_player() then
            show_armor_gui(clicker:get_player_name())
        end
    end,
})
