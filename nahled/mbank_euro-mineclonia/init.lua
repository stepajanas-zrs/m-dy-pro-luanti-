local modname = minetest.get_current_modname()
local storage = minetest.get_mod_storage()

-- Výchozí denní mzda (uložená v mod_storage, aby ji admin mohl měnit)
local DEFAULT_MZDA = 68.50

local function get_daily_wage()
    if storage:contains("daily_wage") then
        return storage:get_float("daily_wage")
    end
    return DEFAULT_MZDA
end

local function set_daily_wage(val)
    local rounded = math.floor(val * 100 + 0.5) / 100
    storage:set_float("daily_wage", rounded)
end

-- Kompletní seznam platidel v centech (od největšího po nejmenší pro rozpočítávání)
local PLATIDLA = {
    {cents = 50000, item = "euro_500", nazev = "500 Euro",   tex = "mbank_euro_500.png", typ = "bankovka"},
    {cents = 20000, item = "euro_200", nazev = "200 Euro",   tex = "mbank_euro_200.png", typ = "bankovka"},
    {cents = 10000, item = "euro_100", nazev = "100 Euro",   tex = "mbank_euro_100.png", typ = "bankovka"},
    {cents = 5000,  item = "euro_50",  nazev = "50 Euro",    tex = "mbank_euro_50.png",  typ = "bankovka"},
    {cents = 2000,  item = "euro_20",  nazev = "20 Euro",    tex = "mbank_euro_20.png",  typ = "bankovka"},
    {cents = 1000,  item = "euro_10",  nazev = "10 Euro",    tex = "mbank_euro_10.png",  typ = "bankovka"},
    {cents = 500,   item = "euro_5",   nazev = "5 Euro",     tex = "mbank_euro_5.png",   typ = "bankovka"},
    {cents = 200,   item = "euro_2",   nazev = "2 Euro",     tex = "mbank_euro_2.png",   typ = "mince"},
    {cents = 100,   item = "euro_1",   nazev = "1 Euro",     tex = "mbank_euro_1.png",   typ = "mince"},
    {cents = 50,    item = "cent_50",  nazev = "50 Centů",   tex = "mbank_cent_50.png",  typ = "mince"},
    {cents = 20,    item = "cent_20",  nazev = "20 Centů",   tex = "mbank_cent_20.png",  typ = "mince"},
    {cents = 10,    item = "cent_10",  nazev = "10 Centů",   tex = "mbank_cent_10.png",  typ = "mince"},
    {cents = 5,     item = "cent_5",   nazev = "5 Centů",    tex = "mbank_cent_5.png",   typ = "mince"},
    {cents = 2,     item = "cent_2",   nazev = "2 Centy",    tex = "mbank_cent_2.png",   typ = "mince"},
    {cents = 1,     item = "cent_1",   nazev = "1 Cent",     tex = "mbank_cent_1.png",   typ = "mince"},
}

local ITEM_TO_CENTS = {}
for _, p in ipairs(PLATIDLA) do
    ITEM_TO_CENTS[modname .. ":" .. p.item] = p.cents
end

-- Pomocné funkce pro účet v mBank (pracujeme v celých centech kvůli přesnosti)
local function get_balance_cents(player_name)
    if not storage:contains("init_" .. player_name) then
        storage:set_string("init_" .. player_name, "true")
        storage:set_int("bal_cents_" .. player_name, 10000) -- 100.00 EUR startovní kapitál
        return 10000
    end
    return storage:get_int("bal_cents_" .. player_name)
end

local function set_balance_cents(player_name, cents)
    storage:set_int("bal_cents_" .. player_name, math.max(0, math.floor(cents + 0.5)))
end

local function eur_to_cents(eur)
    return math.floor((tonumber(eur) or 0) * 100 + 0.5)
end

local function format_cents(cents)
    return string.format("%.2f €", (cents or 0) / 100)
end

-- Rozpočítání částky v centech na konkrétní předměty (bankovky a mince)
local function calculate_payout_items(total_cents, prefer_small)
    local remaining = total_cents
    local items_to_give = {}
    local start_idx = prefer_small and 5 or 1 -- Pokud chce drobnými, začne od 20 EUR níže

    for i = start_idx, #PLATIDLA do
        local p = PLATIDLA[i]
        if remaining >= p.cents then
            local count = math.floor(remaining / p.cents)
            remaining = remaining % p.cents
            table.insert(items_to_give, {name = modname .. ":" .. p.item, count = count})
        end
    end
    if remaining > 0 then
        for i = 1, #PLATIDLA do
            local p = PLATIDLA[i]
            if remaining >= p.cents then
                local count = math.floor(remaining / p.cents)
                remaining = remaining % p.cents
                table.insert(items_to_give, {name = modname .. ":" .. p.item, count = count})
            end
        end
    end
    return items_to_give
end

-- ==========================================
-- 1. REGISTRACE PLATIDEL A mKARTY
-- ==========================================

for _, p in ipairs(PLATIDLA) do
    minetest.register_craftitem(modname .. ":" .. p.item, {
        description = p.nazev .. " (Hotovost)",
        inventory_image = p.tex,
        stack_max = 99,
    })
end

minetest.register_craftitem(modname .. ":mkarta", {
    description = "Platební karta mBank (mKarta)\nKlikni pravým tlačítkem pro otevření mBank",
    inventory_image = "mbank_karta.png",
    stack_max = 1,
    on_use = function(itemstack, user)
        if user and user:is_player() then
            show_mbank_app(user:get_player_name())
        end
        return itemstack
    end,
    on_secondary_use = function(itemstack, user)
        if user and user:is_player() then
            show_mbank_app(user:get_player_name())
        end
        return itemstack
    end
})

-- ==========================================
-- 2. APLIKACE mBank (GUI / ZŮSTATEK / PŘEVODY / ADMIN MZDA)
-- ==========================================

function show_mbank_app(player_name)
    local bal_cents = get_balance_cents(player_name)
    local wage = get_daily_wage()
    local is_admin = minetest.check_player_privs(player_name, {server = true})
    local height = is_admin and 8.2 or 6.6

    local formspec = "size[8," .. height .. "]" ..
        "bgcolor[#1a1a1a;true]" ..
        "box[0,0;7.8,1.1;#E60000]" ..
        "label[0.3,0.25;mBank - Internetové bankovnictví]" ..
        "label[0.3,1.3;Majitel účtu: " .. minetest.colorize("#AAAAAA", player_name) .. "]" ..
        "label[0.3,1.8;Aktuální zůstatek:]" ..
        "label[0.3,2.3;" .. minetest.colorize("#4CAF50", format_cents(bal_cents)) .. "]" ..
        "label[0.3,3.0;Denní mzda: +" .. string.format("%.2f €", wage) .. " (vyplácí se každé herní ráno)]" ..
        "box[0.2,3.6;7.4,0.05;#444444]" ..
        "label[0.3,3.8;Poslat peníze jinému hráči:]" ..
        "field[0.5,4.6;3.5,1;prijemce;Jméno hráče;]" ..
        "field[4.2,4.6;3.5,1;castka;Částka v EUR (např. 15.50);]" ..
        "button[2.5,5.5;3,0.9;odeslat;Odeslat platbu]"

    if is_admin then
        formspec = formspec ..
            "box[0.2,6.5;7.4,0.05;#E60000]" ..
            "label[0.3,6.65;" .. minetest.colorize("#FF8A80", "ADMIN: Nastavení denní mzdy pro všechny hráče") .. "]" ..
            "field[0.5,7.4;4,0.9;nova_mzda;Denní mzda (EUR);" .. string.format("%.2f", wage) .. "]" ..
            "button[4.7,7.15;2.8,0.9;ulozit_mzdu;Uložit mzdu]"
    end

    minetest.show_formspec(player_name, modname .. ":mbank_gui", formspec)
end

minetest.register_chatcommand("mbank", {
    description = "Otevře aplikaci mBank a zobrazí zůstatek v EUR",
    func = function(name)
        show_mbank_app(name)
        return true
    end
})

minetest.register_chatcommand("mzda", {
    params = "<částka_v_EUR>",
    description = "Nastaví výši denní mzdy v eurech (pouze pro adminy)",
    privs = {server = true},
    func = function(name, param)
        local val = tonumber(param)
        if not val or val < 0 then
            return false, "Zadejte platnou částku v eurech (např. /mzda 75.50)"
        end
        set_daily_wage(val)
        return true, "Denní mzda byla nastavena na " .. string.format("%.2f €", val)
    end
})

-- ==========================================
-- 3. BANKOMAT mBank (S VÝBĚREM LIBOVOLNÉ ČÁSTKY)
-- ==========================================

local function show_atm_gui(player_name)
    local bal_cents = get_balance_cents(player_name)
    local formspec = "size[10.2,9.2]" ..
        "bgcolor[#222831;true]" ..
        "box[0,0;10,0.9;#0288D1]" ..
        "label[0.3,0.2;BANKOMAT mBank - Vklady a výběry hotovosti]" ..
        "label[0.3,1.05;Zůstatek na účtu: " .. minetest.colorize("#4CAF50", format_cents(bal_cents)) .. "]" ..
        "box[0.2,1.55;9.6,1.55;#2C353F]" ..
        "label[0.4,1.65;" .. minetest.colorize("#4FC3F7", "RYCHLÝ VÝBĚR LIBOVOLNÉ ČÁSTKY:") .. "]" ..
        "field[0.6,2.45;3.2,0.9;vyber_castka;Částka v EUR (např. 137.45);]" ..
        "button[3.9,2.2;2.8,0.85;vybrat_vlastni;Vybrat částku]" ..
        "button[6.8,2.2;2.8,0.85;vybrat_drobne;Vybrat v drobných]" ..
        "label[0.3,3.25;Rychlý výběr bankovek:]" ..
        "label[3.5,3.25;Rychlý výběr mincí:]" ..
        "label[6.8,3.25;Vklady a karta:]"
    local b_idx = 0
    local m_idx = 0
    for _, p in ipairs(PLATIDLA) do
        if p.typ == "bankovka" then
            local y = 3.65 + (b_idx * 0.62)
            formspec = formspec ..
                "button[0.3," .. y .. ";2.9,0.58;vyber_item_" .. p.item .. ";Vybrat " .. p.nazev .. "]"
            b_idx = b_idx + 1
        else
            local y = 3.65 + (m_idx * 0.56)
            formspec = formspec ..
                "button[3.5," .. y .. ";2.9,0.52;vyber_item_" .. p.item .. ";Vybrat " .. p.nazev .. "]"
            m_idx = m_idx + 1
        end
    end

    formspec = formspec ..
        "button[6.8,3.7;3.0,1.0;vlozit_vse;Vložit VEŠKEROU\nhotovost z inventáře]" ..
        "button[6.8,5.0;3.0,0.9;nova_karta;Vydat novou mKartu\n(Poplatek 5.00 €)]" ..
        "button_exit[6.8,7.3;3.0,0.9;zavrit;Ukončit]"

    minetest.show_formspec(player_name, modname .. ":atm_gui", formspec)
end

minetest.register_node(modname .. ":bankomat", {
    description = "Bankomat mBank",
    tiles = {
        "mbank_bankomat_side.png",
        "mbank_bankomat_side.png",
        "mbank_bankomat_side.png",
        "mbank_bankomat_side.png",
        "mbank_bankomat_side.png",
        "mbank_bankomat_front.png"
    },
    paramtype2 = "facedir",
    groups = {pickaxey = 1, building_block = 1},
    _mcl_blast_resistance = 6,
    _mcl_hardness = 3,
    on_rightclick = function(pos, node, clicker)
        if clicker and clicker:is_player() then
            show_atm_gui(clicker:get_player_name())
        end
    end,
})

-- ==========================================
-- 4. PLATEBNÍ TERMINÁL (BEZKONTAKTNÍ KARTA)
-- ==========================================

local function show_terminal_gui(player_name, pos)
    local meta = minetest.get_meta(pos)
    local owner = meta:get_string("owner")
    local price_cents = meta:get_int("price_cents")
    local item_desc = meta:get_string("item_desc")
    local pos_str = minetest.pos_to_string(pos)

    if player_name == owner then
        local formspec = "size[8,5.5]" ..
            "bgcolor[#1e1e1e;true]" ..
            "label[0.3,0.3;NASTAVENÍ PLATEBNÍHO TERMINÁLU (KARTA)]" ..
            "field[0.5,1.5;7,1;popis;Název zboží / služby;" .. minetest.formspec_escape(item_desc) .. "]" ..
            "field[0.5,2.8;7,1;cena;Cena k zaplacení (v EUR);" .. string.format("%.2f", price_cents / 100) .. "]" ..
            "button_exit[2.5,4.2;3,1;ulozit_terminal;Uložit nastavení]" ..
            "field[0,0;0,0;pos;;" .. pos_str .. "]"
        minetest.show_formspec(player_name, modname .. ":terminal_owner_gui", formspec)
    else
        local bal_cents = get_balance_cents(player_name)
        local formspec = "size[7,5.5]" ..
            "bgcolor[#1e1e1e;true]" ..
            "box[0,0;6.8,0.9;#2E7D32]" ..
            "label[0.3,0.2;BEZKONTAKTNÍ PLATEBNÍ TERMINÁL]" ..
            "label[0.3,1.2;Obchodník: " .. owner .. "]" ..
            "label[0.3,1.7;Položka: " .. (item_desc ~= "" and item_desc or "Zboží") .. "]" ..
            "label[0.3,2.3;Částka k úhradě: " .. minetest.colorize("#FFEB3B", format_cents(price_cents)) .. "]" ..
            "label[0.3,2.9;Váš zůstatek v mBank: " .. format_cents(bal_cents) .. "]" ..
            "button_exit[1.5,3.8;4,1;zaplatit_kartou;Přiložit mKartu a zaplatit]" ..
            "field[0,0;0,0;pos;;" .. pos_str .. "]"
        minetest.show_formspec(player_name, modname .. ":terminal_pay_gui", formspec)
    end
end

minetest.register_node(modname .. ":terminal", {
    description = "Platební terminál na kartu (POS)",
    drawtype = "nodebox",
    paramtype = "light",
    paramtype2 = "facedir",
    node_box = {
        type = "fixed",
        fixed = {{-0.25, -0.5, -0.25, 0.25, -0.2, 0.25}}
    },
    tiles = {
        "mbank_terminal_top.png",
        "mcl_core_coalblock.png",
        "mcl_core_coalblock.png",
        "mcl_core_coalblock.png",
        "mcl_core_coalblock.png",
        "mcl_core_coalblock.png"
    },
    groups = {pickaxey = 1, handy = 1},
    _mcl_hardness = 1,
    after_place_node = function(pos, placer)
        if placer and placer:is_player() then
            local meta = minetest.get_meta(pos)
            local name = placer:get_player_name()
            meta:set_string("owner", name)
            meta:set_int("price_cents", 500)
            meta:set_string("item_desc", "Nákup v obchodě")
            meta:set_string("infotext", "Platební terminál (Majitel: " .. name .. ")")
        end
    end,
    on_rightclick = function(pos, node, clicker)
        if clicker and clicker:is_player() then
            show_terminal_gui(clicker:get_player_name(), pos)
        end
    end,
})

-- ==========================================
-- 5. POKLADNA / KASA PRO PLACENÍ HOTOVOSTÍ
-- ==========================================

local function show_kasa_gui(player_name, pos)
    local meta = minetest.get_meta(pos)
    local owner = meta:get_string("owner")
    local price_cents = meta:get_int("price_cents")
    local item_desc = meta:get_string("item_desc")
    local pos_str = minetest.pos_to_string(pos)
    local spos = pos.x .. "," .. pos.y .. "," .. pos.z

    if player_name == owner then
        local formspec = "size[9,8.5]" ..
            "bgcolor[#263238;true]" ..
            "box[0,0;8.8,0.9;#37474F]" ..
            "label[0.3,0.2;POKLADNA (KASA) - Správa tržeb v hotovosti]" ..
            "field[0.5,1.4;4.5,0.9;popis;Název zboží / služby;" .. minetest.formspec_escape(item_desc) .. "]" ..
            "field[5.2,1.4;2.2,0.9;cena;Cena (EUR);" .. string.format("%.2f", price_cents / 100) .. "]" ..
            "button[7.5,1.15;1.2,0.9;ulozit_kasu;Uložit]" ..
            "label[0.4,2.4;Pokladní zásuvka (zde se ukládají zaplacené bankovky a mince):]" ..
            "list[nodemeta:" .. spos .. ";drawer;0.4,2.9;8,2;]" ..
            "list[current_player;main;0.4,5.2;8,3;]" ..
            "listring[nodemeta:" .. spos .. ";drawer]" ..
            "listring[current_player;main]" ..
            "field[0,0;0,0;pos;;" .. pos_str .. "]"
        minetest.show_formspec(player_name, modname .. ":kasa_owner_gui", formspec)
    else
        local formspec = "size[7.5,5.5]" ..
            "bgcolor[#263238;true]" ..
            "box[0,0;7.3,0.9;#1B5E20]" ..
            "label[0.3,0.2;POKLADNA - PLATBA V HOTOVOSTI]" ..
            "label[0.3,1.2;Obchodník: " .. owner .. "]" ..
            "label[0.3,1.7;Položka: " .. (item_desc ~= "" and item_desc or "Nákup") .. "]" ..
            "label[0.3,2.3;Částka k zaplacení: " .. minetest.colorize("#FFEB3B", format_cents(price_cents)) .. "]" ..
            "label[0.3,2.9;" .. minetest.colorize("#B0BEC5", "Kasa automaticky vezme peníze z inventáře a vrátí drobné.") .. "]" ..
            "button_exit[1.5,3.8;4.5,1;zaplatit_hotove;Zaplatit v hotovosti]" ..
            "field[0,0;0,0;pos;;" .. pos_str .. "]"
        minetest.show_formspec(player_name, modname .. ":kasa_pay_gui", formspec)
    end
end

minetest.register_node(modname .. ":kasa", {
    description = "Pokladna (Kasa na hotovost)",
    tiles = {
        "mbank_kasa_side.png",
        "mbank_kasa_side.png",
        "mbank_kasa_side.png",
        "mbank_kasa_side.png",
        "mbank_kasa_side.png",
        "mbank_kasa_front.png"
    },
    paramtype2 = "facedir",
    groups = {pickaxey = 1, building_block = 1},
    _mcl_hardness = 2,
    after_place_node = function(pos, placer)
        if placer and placer:is_player() then
            local meta = minetest.get_meta(pos)
            local inv = meta:get_inventory()
            inv:set_size("drawer", 16)
            local name = placer:get_player_name()
            meta:set_string("owner", name)
            meta:set_int("price_cents", 1000)
            meta:set_string("item_desc", "Nákup za hotové")
            meta:set_string("infotext", "Pokladna (Majitel: " .. name .. ") - 10.00 €")
        end
    end,
    can_dig = function(pos, player)
        local meta = minetest.get_meta(pos)
        local inv = meta:get_inventory()
        return inv:is_empty("drawer") and (player and player:get_player_name() == meta:get_string("owner"))
    end,
    on_rightclick = function(pos, node, clicker)
        if clicker and clicker:is_player() then
            show_kasa_gui(clicker:get_player_name(), pos)
        end
    end,
})
-- ==========================================
-- 6. PRODEJNÍ TRUHLA S PLATEBNÍM TERMINÁLEM
-- ==========================================

local function show_shop_chest_gui(player_name, pos)
    local meta = minetest.get_meta(pos)
    local owner = meta:get_string("owner")
    local price_cents = meta:get_int("price_cents")
    local pos_str = minetest.pos_to_string(pos)
    local spos = pos.x .. "," .. pos.y .. "," .. pos.z

    if player_name == owner then
        local formspec = "size[9,9.2]" ..
            "bgcolor[#1e1e1e;true]" ..
            "label[0.3,0.2;PRODEJNÍ TRUHLA - Nastavení obchodu]" ..
            "label[0.3,0.7;Vzorek zboží (počet ks za 1 platbu):]" ..
            "list[nodemeta:" .. spos .. ";sample;0.5,1.2;1,1;]" ..
            "field[2.2,1.5;3,0.9;cena;Cena (EUR);" .. string.format("%.2f", price_cents / 100) .. "]" ..
            "button[5.4,1.25;2.8,0.9;ulozit_truhlu;Uložit cenu]" ..
            "label[0.3,2.4;Sklad zboží (zde doplňujte zásoby):]" ..
            "list[nodemeta:" .. spos .. ";stock;0.5,2.9;8,2;]" ..
            "list[current_player;main;0.5,5.3;8,3;]" ..
            "listring[nodemeta:" .. spos .. ";stock]" ..
            "listring[current_player;main]" ..
            "field[0,0;0,0;pos;;" .. pos_str .. "]"
        minetest.show_formspec(player_name, modname .. ":shop_owner_gui", formspec)
    else
        local inv = meta:get_inventory()
        local sample = inv:get_stack("sample", 1)
        local item_label = "Žádné zboží"
        local stock_count = 0

        if not sample:is_empty() then
            item_label = sample:get_count() .. "x " .. sample:get_short_description()
            for i = 1, inv:get_size("stock") do
                local st = inv:get_stack("stock", i)
                if st:get_name() == sample:get_name() then
                    stock_count = stock_count + st:get_count()
                end
            end
        end

        local bal_cents = get_balance_cents(player_name)
        local formspec = "size[7.5,5.8]" ..
            "bgcolor[#1e1e1e;true]" ..
            "box[0,0;7.3,0.9;#2E7D32]" ..
            "label[0.3,0.2;SAMOOBSLUŽNÝ OBCHOD (mKarta)]" ..
            "label[0.3,1.2;Obchodník: " .. owner .. "]" ..
            "label[0.3,1.7;Nabídka: " .. minetest.colorize("#4FC3F7", item_label) .. "]" ..
            "label[0.3,2.2;Skladem: " .. stock_count .. " ks]" ..
            "label[0.3,2.8;Cena: " .. minetest.colorize("#FFEB3B", format_cents(price_cents)) .. "]" ..
            "label[0.3,3.3;Váš zůstatek v mBank: " .. format_cents(bal_cents) .. "]" ..
            "button_exit[1.5,4.2;4.5,1;koupit_z_truhly;Zaplatit mKartou a koupit]" ..
            "field[0,0;0,0;pos;;" .. pos_str .. "]"
        minetest.show_formspec(player_name, modname .. ":shop_buy_gui", formspec)
    end
end

minetest.register_node(modname .. ":prodejni_truhla", {
    description = "Prodejní truhla s platebním terminálem",
    tiles = {
        "mcl_chests_normal.png",
        "mcl_chests_normal.png",
        "mbank_truhla_front.png",
        "mbank_truhla_front.png",
        "mbank_truhla_front.png",
        "mbank_truhla_front.png"
    },
    paramtype2 = "facedir",
    groups = {axey = 1, building_block = 1},
    _mcl_hardness = 2,
    after_place_node = function(pos, placer)
        if placer and placer:is_player() then
            local meta = minetest.get_meta(pos)
            local inv = meta:get_inventory()
            inv:set_size("sample", 1)
            inv:set_size("stock", 16)
            local name = placer:get_player_name()
            meta:set_string("owner", name)
            meta:set_int("price_cents", 500)
            meta:set_string("infotext", "Prodejní truhla (Majitel: " .. name .. ")")
        end
    end,
    can_dig = function(pos, player)
        local meta = minetest.get_meta(pos)
        local inv = meta:get_inventory()
        return inv:is_empty("stock") and inv:is_empty("sample") and (player and player:get_player_name() == meta:get_string("owner"))
    end,
    on_rightclick = function(pos, node, clicker)
        if clicker and clicker:is_player() then
            show_shop_chest_gui(clicker:get_player_name(), pos)
        end
    end,
})

-- ==========================================
-- 7. ZPRACOVÁNÍ VŠECH FORMULÁŘŮ A TRANSAKCÍ
-- ==========================================

minetest.register_on_player_receive_fields(function(player, formname, fields)
    local name = player:get_player_name()
    local inv = player:get_inventory()

    -- mBank převod a admin mzda
    if formname == modname .. ":mbank_gui" then
        if fields.odeslat then
            local target = fields.prijemce
            local cents = eur_to_cents(fields.castka)
            local bal = get_balance_cents(name)

            if not target or target == "" or cents <= 0 then
                minetest.chat_send_player(name, minetest.colorize("#FF5252", "[mBank] Neplatné údaje pro platbu."))
                return true
            end
            if bal < cents then
                minetest.chat_send_player(name, minetest.colorize("#FF5252", "[mBank] Nedostatek prostředků na účtu!"))
                return true
            end

            set_balance_cents(name, bal - cents)
            set_balance_cents(target, get_balance_cents(target) + cents)
            minetest.chat_send_player(name, minetest.colorize("#4CAF50", "[mBank] Odesláno " .. format_cents(cents) .. " hráči " .. target .. "."))
            if minetest.get_player_by_name(target) then
                minetest.chat_send_player(target, minetest.colorize("#4CAF50", "[mBank] Příchozí platba +" .. format_cents(cents) .. " od hráče " .. name .. "."))
            end
            show_mbank_app(name)
            return true
        elseif fields.ulozit_mzdu and minetest.check_player_privs(name, {server = true}) then
            local val = tonumber(fields.nova_mzda)
            if val and val >= 0 then
                set_daily_wage(val)
                minetest.chat_send_player(name, minetest.colorize("#4CAF50", "[mBank Admin] Denní mzda změněna na " .. string.format("%.2f €", val)))
            end
            show_mbank_app(name)
            return true
        end
    end

    -- Bankomat
    if formname == modname .. ":atm_gui" then
        local bal = get_balance_cents(name)
        local handled = false

        if fields.vybrat_vlastni or fields.vybrat_drobne then
            local cents = eur_to_cents(fields.vyber_castka)
            if cents <= 0 then
                minetest.chat_send_player(name, minetest.colorize("#FF5252", "[Bankomat] Zadejte platnou částku větší než 0 €."))
            elseif bal < cents then
                minetest.chat_send_player(name, minetest.colorize("#FF5252", "[Bankomat] Nedostatek peněz na účtu!"))
            else
                local prefer_small = (fields.vybrat_drobne ~= nil)
                local items = calculate_payout_items(cents, prefer_small)
                local can_fit = true
                for _, it in ipairs(items) do
                    local stack = ItemStack(it.name .. " " .. it.count)
                    if not inv:room_for_item("main", stack) then
                        can_fit = false
                        break
                    end
                end
                if not can_fit then
                    minetest.chat_send_player(name, minetest.colorize("#FF5252", "[Bankomat] Nemáte dostatek volných slotů v inventáři!"))
                else
                    set_balance_cents(name, bal - cents)
                    for _, it in ipairs(items) do
                        inv:add_item("main", ItemStack(it.name .. " " .. it.count))
                    end
                    minetest.chat_send_player(name, minetest.colorize("#4CAF50", "[Bankomat] Vybráno " .. format_cents(cents) .. " v hotovosti."))
                end
            end
            handled = true
        end
        -- Rychlý výběr jednotlivých platidel
        if not handled then
            for _, p in ipairs(PLATIDLA) do
                if fields["vyber_item_" .. p.item] then
                    local full_name = modname .. ":" .. p.item
                    if bal >= p.cents then
                        if inv:room_for_item("main", full_name .. " 1") then
                            set_balance_cents(name, bal - p.cents)
                            inv:add_item("main", full_name .. " 1")
                            minetest.chat_send_player(name, "[Bankomat] Vybráno " .. p.nazev .. ".")
                        else
                            minetest.chat_send_player(name, "[Bankomat] Plný inventář!")
                        end
                    else
                        minetest.chat_send_player(name, "[Bankomat] Nedostatek peněz na účtu.")
                    end
                    handled = true
                    break
                end
            end
        end

        if fields.vlozit_vse then
            local total_deposited = 0
            for i = 1, inv:get_size("main") do
                local stack = inv:get_stack("main", i)
                local c = ITEM_TO_CENTS[stack:get_name()]
                if c then
                    total_deposited = total_deposited + (c * stack:get_count())
                    inv:set_stack("main", i, ItemStack(""))
                end
            end
            if total_deposited > 0 then
                set_balance_cents(name, bal + total_deposited)
                minetest.chat_send_player(name, minetest.colorize("#4CAF50", "[Bankomat] Vložena veškerá hotovost: +" .. format_cents(total_deposited)))
            else
                minetest.chat_send_player(name, "[Bankomat] Nemáte v inventáři žádné bankovky ani mince.")
            end
            handled = true
        elseif fields.nova_karta then
            if bal >= 500 then
                set_balance_cents(name, bal - 500)
                inv:add_item("main", modname .. ":mkarta 1")
                minetest.chat_send_player(name, "[Bankomat] Vydána nová mKarta (poplatek 5.00 €).")
            else
                minetest.chat_send_player(name, "[Bankomat] Nemáte 5.00 € na vydání karty.")
            end
            handled = true
        end

        if handled then
            show_atm_gui(name)
        end
        return true
    end

    -- Nastavení platebního terminálu
    if formname == modname .. ":terminal_owner_gui" and fields.ulozit_terminal then
        local pos = minetest.string_to_pos(fields.pos)
        if pos then
            local meta = minetest.get_meta(pos)
            local cents = math.max(0, eur_to_cents(fields.cena))
            meta:set_int("price_cents", cents)
            meta:set_string("item_desc", fields.popis or "Zboží")
            meta:set_string("infotext", "Terminál: " .. (fields.popis or "Zboží") .. " (" .. format_cents(cents) .. ")")
            minetest.chat_send_player(name, "[Terminál] Cena nastavena na " .. format_cents(cents))
        end
        return true
    end

    -- Platba kartou na terminálu
    if formname == modname .. ":terminal_pay_gui" and fields.zaplatit_kartou then
        local pos = minetest.string_to_pos(fields.pos)
        if not pos then return true end
        if not inv:contains_item("main", modname .. ":mkarta 1") then
            minetest.chat_send_player(name, minetest.colorize("#FF5252", "[Terminál] Platba zamítnuta! Nemáte v inventáři mKartu."))
            return true
        end
        local meta = minetest.get_meta(pos)
        local owner = meta:get_string("owner")
        local price = meta:get_int("price_cents")
        local bal = get_balance_cents(name)
        if bal < price then
            minetest.chat_send_player(name, minetest.colorize("#FF5252", "[Terminál] Nedostatek prostředků na účtu."))
            return true
        end
        set_balance_cents(name, bal - price)
        set_balance_cents(owner, get_balance_cents(owner) + price)
        minetest.chat_send_player(name, minetest.colorize("#4CAF50", "[Terminál] Zaplaceno " .. format_cents(price) .. " kartou mBank!"))
        if minetest.get_player_by_name(owner) then
            minetest.chat_send_player(owner, minetest.colorize("#4CAF50", "[mBank] Platba přes terminál: +" .. format_cents(price) .. " od " .. name))
        end
        return true
    end

    -- Nastavení pokladny (Kasy)
    if formname == modname .. ":kasa_owner_gui" and fields.ulozit_kasu then
        local pos = minetest.string_to_pos(fields.pos)
        if pos then
            local meta = minetest.get_meta(pos)
            local cents = math.max(0, eur_to_cents(fields.cena))
            meta:set_int("price_cents", cents)
            meta:set_string("item_desc", fields.popis or "Nákup")
            meta:set_string("infotext", "Pokladna: " .. (fields.popis or "Nákup") .. " (" .. format_cents(cents) .. ")")
            minetest.chat_send_player(name, "[Pokladna] Cena nastavena na " .. format_cents(cents))
            show_kasa_gui(name, pos)
        end
        return true
    end

    -- Platba v hotovosti na pokladně (Kase)
    if formname == modname .. ":kasa_pay_gui" and fields.zaplatit_hotove then
        local pos = minetest.string_to_pos(fields.pos)
        if not pos then return true end
        local meta = minetest.get_meta(pos)
        local owner = meta:get_string("owner")
        local price = meta:get_int("price_cents")
        local drawer_inv = meta:get_inventory()

        local player_cash_cents = 0
        for i = 1, inv:get_size("main") do
            local st = inv:get_stack("main", i)
            local c = ITEM_TO_CENTS[st:get_name()]
            if c then
                player_cash_cents = player_cash_cents + (c * st:get_count())
            end
        end

        if player_cash_cents < price then
            minetest.chat_send_player(name, minetest.colorize("#FF5252", "[Pokladna] Nemáte dostatek hotovosti! Potřebujete " .. format_cents(price) .. ", máte u sebe " .. format_cents(player_cash_cents) .. "."))
            return true
        end

        local payment_items = calculate_payout_items(price, false)
        for _, it in ipairs(payment_items) do
            if not drawer_inv:room_for_item("drawer", ItemStack(it.name .. " " .. it.count)) then
                minetest.chat_send_player(name, minetest.colorize("#FF5252", "[Pokladna] Zásuvka pokladny je plná! Obchodník ji musí nejprve vybrat."))
                return true
            end
        end

        for i = 1, inv:get_size("main") do
            local st = inv:get_stack("main", i)
            if ITEM_TO_CENTS[st:get_name()] then
                inv:set_stack("main", i, ItemStack(""))
            end
        end

        local change_cents = player_cash_cents - price
        if change_cents > 0 then
            local change_items = calculate_payout_items(change_cents, false)
            for _, it in ipairs(change_items) do
                inv:add_item("main", ItemStack(it.name .. " " .. it.count))
            end
        end

        for _, it in ipairs(payment_items) do
            drawer_inv:add_item("drawer", ItemStack(it.name .. " " .. it.count))
        end

        minetest.chat_send_player(name, minetest.colorize("#4CAF50", "[Pokladna] Zaplaceno " .. format_cents(price) .. " v hotovosti! Vráceno: " .. format_cents(change_cents)))
        if minetest.get_player_by_name(owner) then
            minetest.chat_send_player(owner, minetest.colorize("#4CAF50", "[Pokladna] Zákazník " .. name .. " zaplatil " .. format_cents(price) .. " v hotovosti do vaší kasy!"))
        end
        return true
    end

    -- Nastavení prodejní truhly
    if formname == modname .. ":shop_owner_gui" and fields.ulozit_truhlu then
        local pos = minetest.string_to_pos(fields.pos)
        if pos then
            local meta = minetest.get_meta(pos)
            local cents = math.max(0, eur_to_cents(fields.cena))
            meta:set_int("price_cents", cents)
            meta:set_string("infotext", "Prodejní truhla (" .. format_cents(cents) .. ")")
            minetest.chat_send_player(name, "[Obchod] Cena nastavena na " .. format_cents(cents))
            show_shop_chest_gui(name, pos)
        end
        return true
    end
    -- Nákup z prodejní truhly kartou
    if formname == modname .. ":shop_buy_gui" and fields.koupit_z_truhly then
        local pos = minetest.string_to_pos(fields.pos)
        if not pos then return true end
        if not inv:contains_item("main", modname .. ":mkarta 1") then
            minetest.chat_send_player(name, minetest.colorize("#FF5252", "[Obchod] Nemáte v inventáři platební kartu mBank!"))
            return true
        end

        local meta = minetest.get_meta(pos)
        local owner = meta:get_string("owner")
        local price = meta:get_int("price_cents")
        local shop_inv = meta:get_inventory()
        local sample = shop_inv:get_stack("sample", 1)

        if sample:is_empty() then
            minetest.chat_send_player(name, minetest.colorize("#FF5252", "[Obchod] Tento automat není nastaven."))
            return true
        end
        if not shop_inv:contains_item("stock", sample) then
            minetest.chat_send_player(name, minetest.colorize("#FF5252", "[Obchod] Zboží je vyprodáno!"))
            return true
        end
        if not inv:room_for_item("main", sample) then
            minetest.chat_send_player(name, minetest.colorize("#FF5252", "[Obchod] Nemáte místo v inventáři!"))
            return true
        end

        local bal = get_balance_cents(name)
        if bal < price then
            minetest.chat_send_player(name, minetest.colorize("#FF5252", "[Obchod] Nedostatek peněz na účtu!"))
            return true
        end

        shop_inv:remove_item("stock", sample)
        inv:add_item("main", sample)
        set_balance_cents(name, bal - price)
        set_balance_cents(owner, get_balance_cents(owner) + price)

        minetest.chat_send_player(name, minetest.colorize("#4CAF50", "[Obchod] Zakoupeno " .. sample:get_count() .. "x " .. sample:get_short_description() .. " za " .. format_cents(price)))
        if minetest.get_player_by_name(owner) then
            minetest.chat_send_player(owner, minetest.colorize("#4CAF50", "[mBank] Prodej v truhle: +" .. format_cents(price) .. " od " .. name))
        end
        return true
    end
end)

-- ==========================================
-- 8. AUTOMATICKÁ DENNÍ MZDA
-- ==========================================

local last_day = nil
local timer = 0

minetest.register_globalstep(function(dtime)
    timer = timer + dtime
    if timer < 5 then return end
    timer = 0

    local current_day = minetest.get_day_count()
    if not current_day then return end

    if not last_day then
        last_day = current_day
        return
    end

    if current_day > last_day then
        last_day = current_day
        local wage_cents = eur_to_cents(get_daily_wage())
        for _, player in ipairs(minetest.get_connected_players()) do
            local name = player:get_player_name()
            local new_bal = get_balance_cents(name) + wage_cents
            set_balance_cents(name, new_bal)
            minetest.chat_send_player(name, minetest.colorize("#4CAF50",
                "[mBank] Výplata denní mzdy! Připsáno +" .. format_cents(wage_cents) ..
                ". Aktuální zůstatek: " .. format_cents(new_bal)))
        end
    end
end)

-- ==========================================
-- 9. ROZMĚŇOVÁNÍ PENĚZ V INVENTÁŘI (CRAFTING)
-- ==========================================

local rozmeneni = {
    {in_item = "euro_500", out_item = "euro_200 2"},
    {in_item = "euro_200", out_item = "euro_100 2"},
    {in_item = "euro_100", out_item = "euro_50 2"},
    {in_item = "euro_50",  out_item = "euro_20 2"},
    {in_item = "euro_20",  out_item = "euro_10 2"},
    {in_item = "euro_10",  out_item = "euro_5 2"},
    {in_item = "euro_5",   out_item = "euro_2 2"},
    {in_item = "euro_2",   out_item = "euro_1 2"},
    {in_item = "euro_1",   out_item = "cent_50 2"},
    {in_item = "cent_50",  out_item = "cent_20 2"},
    {in_item = "cent_20",  out_item = "cent_10 2"},
    {in_item = "cent_10",  out_item = "cent_5 2"},
    {in_item = "cent_5",   out_item = "cent_2 2"},
    {in_item = "cent_2",   out_item = "cent_1 2"},
}

for _, r in ipairs(rozmeneni) do
    minetest.register_craft({
        type = "shapeless",
        output = modname .. ":" .. r.out_item,
        recipe = {modname .. ":" .. r.in_item}
    })
end

-- ==========================================
-- 10. RECEPTY NA VÝROBU ZAŘÍZENÍ
-- ==========================================

minetest.register_craft({
    output = modname .. ":mkarta",
    recipe = {
        {"mcl_core:paper", "mesecons:redstone", "mcl_core:iron_ingot"}
    }
})

minetest.register_craft({
    output = modname .. ":bankomat",
    recipe = {
        {"mcl_core:iron_ingot", "mcl_core:iron_ingot", "mcl_core:iron_ingot"},
        {"mcl_core:iron_ingot", "mcl_core:emerald", "mcl_core:iron_ingot"},
        {"mcl_core:iron_ingot", "mesecons:redstone", "mcl_core:iron_ingot"}
    }
})

minetest.register_craft({
    output = modname .. ":terminal",
    recipe = {
        {"", "mcl_core:glass", ""},
        {"mcl_core:iron_ingot", "mesecons:redstone", "mcl_core:iron_ingot"}
    }
})

minetest.register_craft({
    output = modname .. ":kasa",
    recipe = {
        {"mcl_core:iron_ingot", "mcl_core:glass", "mcl_core:iron_ingot"},
        {"mcl_core:iron_ingot", "mcl_chests:chest", "mcl_core:iron_ingot"}
    }
})

minetest.register_craft({
    type = "shapeless",
    output = modname .. ":prodejni_truhla",
    recipe = {"mcl_chests:chest", modname .. ":terminal"}
})
-- ==========================================
-- 11. VEŘEJNÉ API PRO OSTATNÍ MODY (NAPŘ. AUTOMATY)
-- ==========================================
mbank_euro = {}

function mbank_euro.get_balance_cents(player_name)
    return get_balance_cents(player_name)
end

function mbank_euro.pay_from_account(player_name, price_cents)
    local bal = get_balance_cents(player_name)
    if bal < price_cents then
        return false, "Nedostatek prostředků na účtu v mBank!"
    end
    set_balance_cents(player_name, bal - price_cents)
    return true, "Zaplaceno " .. format_cents(price_cents)
end
