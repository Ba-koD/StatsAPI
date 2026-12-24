-- One function per behaviour that broke once. Every case starts from a fresh game (see run at the bottom).
local W, FILES = ...
local MC = W.MC
local um, pm, eq
local function boot(...) W.boot(...); um, pm = StatsAPI.stats.unifiedMultipliers, StatsAPI.stats.playerMultipliers end
local function near(name, got, want) eq(name, math.abs(got - want) < 1e-4 and want or got, want) end
local function newRun(...) W.start(false, ...); W.tick(1) end
local function reopen(...) W.exit(true); boot(); W.start(true, ...); W.tick(2) end
local function evaluate(p) p:AddCacheFlags(0xFFFF); p:EvaluateItems() end
local function last(p) return StatsAPI.stats.unifiedMultipliers["s" .. p.InitSeed].statMultipliers.Damage.current end
local function hud() return table.concat(W.drawn, " ") end
local T = {}

---------------------------------------------------------------- where one run ends and the next begins
function T.same_seed_starts_clean()
  local p = W.player { seed = 111 }; newRun(p)
  um:SetItemMultiplier(p, 100, "Damage", 2, "x"); um:SetItemAddition(p, 101, "Luck", 3, "y"); pm:SetMultiplier(p, "z", "Speed", 1.5); W.tick(2)
  near("first run", p.Damage, 7)
  W.exit(true); local q = W.player { seed = 111 }; newRun(q); W.tick(2)
  near("damage", q.Damage, 3.5); near("luck", q.Luck, 0); near("speed", q.MoveSpeed, 1)
end
function T.no_exit_or_init_event_still_starts_clean()
  local p = W.player { seed = 111 }; newRun(p); um:SetItemMultiplier(p, 100, "Damage", 2, "x"); W.tick(1)
  W.noInitEvent = true; local q = W.player { seed = 111 }; newRun(q); W.tick(2); near("damage", q.Damage, 3.5)
end
function T.last_run_leaves_no_tables()
  for seed = 1, 5 do local p = W.player { seed = seed }; newRun(p); um:SetItemMultiplier(p, 1, "Damage", 2); W.exit(false) end
  newRun(W.player { seed = 6 })
  local tables = 0; for key in pairs(um) do if tostring(key):match("^s%d+$") then tables = tables + 1 end end
  eq("player tables", tables, 1)
end
-- The old player is evaluated once more after the exit event, and with the same seed has the same key.
function T.late_evaluation_of_the_old_player_does_not_leak()
  RegisterMod("Item"):AddCallback(MC.MC_EVALUATE_CACHE, function(_, p, flag)
    if flag == CacheFlag.CACHE_DAMAGE and p:HasCollectible(777) then um:SetItemMultiplier(p, "item", "Damage", 2) end end)
  newRun(W.player { seed = 9, items = { [777] = 1 } }); W.tick(2); W.exit(true)
  local q = W.player { seed = 9 }; newRun(q); W.tick(2); near("damage", q.Damage, 3.5)
end
function T.values_registered_before_the_start_event_stay()
  local once = true
  RegisterMod("Once"):AddCallback(MC.MC_POST_PLAYER_INIT, function(_, p)
    if once then once = false; pm:SetMultiplier(p, "a", "Damage", 2); um:SetItemAddition(p, "b", "Luck", 1); um:SetItemMultiplier(p, "c", "Speed", 1.5) end end)
  local p = W.player { seed = 5 }; newRun(p); W.tick(3); evaluate(p)
  near("slot", p.Damage, 7); near("addition", p.Luck, 1); near("multiplier", p.MoveSpeed, 1.5)
  eq("on the HUD", hud():find("x1.50", 1, true) ~= nil, true)
end
function T.a_player_who_joins_later_changes_nothing()
  local a, b = W.player { seed = 1 }, W.player { seed = 2 }; newRun(a); um:SetItemMultiplier(a, 1, "Damage", 2); W.tick(1)
  W.setPlayers(a, b); W.run(MC.MC_POST_PLAYER_INIT, b); evaluate(a); W.tick(1); near("damage", a.Damage, 7)
end

---------------------------------------------------------------- saving and continuing
function T.continue_restores_values()
  local p = W.player { seed = 111 }; newRun(p)
  um:SetItemMultiplier(p, 100, "Damage", 2, "A"); um:SetItemMultiplier(p, 101, "Damage", 1.5, "B"); um:SetItemMultiplierDisabled(p, 101, "Damage", true)
  um:SetItemAddition(p, "text key", "Tears", 0.3, "C"); um:SetItemAdditiveMultiplier(p, 103, "Luck", 1.5, "D"); W.tick(2)
  local fire = p.MaxFireDelay
  for _ = 1, 3 do p = W.player { seed = 111 }; reopen(p); near("damage", p.Damage, 7); near("fire delay", p.MaxFireDelay, fire) end
  um:SetItemMultiplierDisabled(p, 101, "Damage", false); W.tick(1); near("enabled again", p.Damage, 10.5)
end
function T.new_multiplier_after_continue_is_the_last_one()
  local p = W.player { seed = 111 }; newRun(p)
  for i = 1, 3 do um:SetItemMultiplier(p, 100 + i, "Damage", 1 + i / 10, "old") end; W.tick(1)
  local q = W.player { seed = 111 }; reopen(q); near("restored", last(q), 1.3)
  um:SetItemMultiplier(q, 200, "Damage", 3, "new"); near("new", last(q), 3)
end
function T.same_value_again_keeps_its_place()
  local p = W.player { seed = 1 }; newRun(p)
  for i = 1, 9 do um:SetItemMultiplier(p, i, "Damage", 1 + i / 10) end; W.tick(1)
  for i = 1, 8 do um:SetItemMultiplier(p, i, "Damage", 1 + i / 10) end
  near("last", last(p), 1.9)
end
-- Cain has a vanilla x1.2. The restored multiplier came after it and stays the last one.
function T.continue_keeps_the_last_multiplier_over_vanilla()
  local cain = PlayerType.PLAYER_CAIN
  local p = W.player { seed = 1, type = cain }; newRun(p); W.tick(1); um:SetItemMultiplier(p, 5, "Damage", 3); W.tick(1); local before = hud():match("^x[%d.]+")
  eq("before", before, "x3.00")
  reopen(W.player { seed = 1, type = cain }); eq("after", hud():match("^x[%d.]+"), before)
end
function T.hidden_form_is_saved()
  local shown, hidden = W.player { seed = 1, type = 29 }, W.player { seed = 2, type = 38 }; newRun(shown)
  W.setPlayers(hidden); um:SetItemMultiplier(hidden, 5, "Damage", 2); W.tick(2); W.setPlayers(shown); W.tick(1)
  shown, hidden = W.player { seed = 1, type = 29 }, W.player { seed = 2, type = 38 }
  for _ = 1, 2 do reopen(shown) end
  W.setPlayers(hidden); evaluate(hidden); W.tick(1); near("damage", hidden.Damage, 7)
  eq("on the HUD", hud():find("x2.00", 1, true) ~= nil, true)
end
function T.new_floor_saves()
  local p = W.player { seed = 4 }; newRun(p); um:SetItemMultiplier(p, 5, "Damage", 2); W.tick(1); W.run(MC.MC_POST_NEW_LEVEL); um:SetItemMultiplier(p, 6, "Damage", 2)
  boot(); local q = W.player { seed = 4 }; W.start(true, q); W.tick(2); near("value of the floor start", q.Damage, 7)
end
function T.first_floor_event_of_a_continued_run_does_not_overwrite_the_save()
  local p = W.player { seed = 4 }; newRun(p); um:SetItemMultiplier(p, 5, "Damage", 2); W.exit(true)
  local q = W.player { seed = 4 }; W.start(true, q); W.tick(2); near("same session", q.Damage, 7)
end
function T.a_number_that_is_not_finite_is_refused()
  local p = W.player { seed = 3 }; newRun(p); StatsAPI:SetDisplayMode("final"); um:SetItemMultiplier(p, 1, "Luck", 2); um:SetItemAddition(p, 1, "Luck", 1)
  for _, bad in ipairs({ 1 / 0, -1 / 0, 0 / 0 }) do
    um:SetItemMultiplier(p, 2, "Damage", bad); um:MultiplyItemMultiplier(p, 2, "Damage", bad); um:SetItemAddition(p, 2, "Damage", bad); um:SetItemAdditiveMultiplier(p, 2, "Damage", bad)
    pm:SetMultiplier(p, 2, "Damage", bad); pm:MultiplyMultiplier(p, 2, "Damage", bad); pm:SetAddition(p, 2, "Damage", bad); pm:SetAdditiveMultiplier(p, 2, "Damage", bad)
  end
  W.tick(1); near("damage", p.Damage, 3.5)
  um:SetItemMultiplier(p, 3, "Range", 1e200); um:SetItemMultiplier(p, 4, "Range", 1e200) -- the product overflows
  eq("overflow", um:MultiplyItemMultiplier(p, 3, "Range", 1e200), nil); W.tick(1)
  local q = W.player { seed = 3 }; reopen(q); eq("settings", StatsAPI:GetDisplayMode(), "final"); near("other multiplier", q.Luck, 2)
end
function T.number_as_text_still_works()
  local p = W.player { seed = 3 }; newRun(p); um:SetItemMultiplier(p, 1, "Damage", "2"); W.tick(1); near("damage", p.Damage, 7)
end
function T.broken_save_file()
  for _, text in ipairs({ '{"runData":{"players"', "", "[]", "null" }) do W.disk[1] = text; boot(); newRun(W.player { seed = 1 }); eq("mode for " .. text, StatsAPI:GetDisplayMode(), "both") end
end
function T.settings_belong_to_their_save_slot()
  W.slot = 2; boot(); newRun(W.player { seed = 3 }); StatsAPI:SetDisplayMode("final"); W.exit(true)
  W.slot = 1; boot(); W.slot = 2; newRun(W.player { seed = 4 }); eq("mode", StatsAPI:GetDisplayMode(), "final")
  W.exit(true); eq("saved", W.disk[2]:match('"displayMode":"(%a+)"'), "final")
end
function T.setting_changed_before_a_run_survives_it()
  newRun(W.player { seed = 1 }); W.exit(true); StatsAPI:SetDisplayMode("last"); newRun(W.player { seed = 2 }); eq("mode", StatsAPI:GetDisplayMode(), "last")
end

---------------------------------------------------------------- the cache queue
function T.change_during_an_evaluation_is_not_lost()
  local on = false
  RegisterMod("Chain"):AddCallback(MC.MC_EVALUATE_CACHE, function(_, p, flag)
    if on and flag == CacheFlag.CACHE_DAMAGE then um:SetItemMultiplier(p, "u", "Speed", 1.5); pm:SetMultiplier(p, "s", "Range", 2) end end)
  local p = W.player { seed = 3 }; newRun(p); on = true; um:SetItemMultiplier(p, 1, "Damage", 2); W.tick(4)
  near("speed", p.MoveSpeed, 1.5); near("range", p.TearRange, 520)
end
-- README example 1-2 and the slot example, each registering on every evaluation, with two players
function T.registering_on_every_evaluation_settles()
  RegisterMod("A"):AddCallback(MC.MC_EVALUATE_CACHE, function(_, _, flag)
    if flag ~= CacheFlag.CACHE_DAMAGE then return end
    for i = 0, Game():GetNumPlayers() - 1 do local p = Isaac.GetPlayer(i); um:SetItemMultiplier(p, "a", "Damage", 1.2); um:SetItemMultiplier(p, "a", "Speed", 1.1) end end)
  RegisterMod("B"):AddCallback(MC.MC_EVALUATE_CACHE, function(_, p) pm:SetMultiplier(p, "b", "Damage", 2); pm:SetMultiplier(p, "b", "Luck", 2); um:SetItemMultiplier(p, "b", "speling", 2) end)
  local a, b = W.player { seed = 1 }, W.player { seed = 2, index = 1 }; newRun(a, b); W.tick(5)
  near("P1", a.Damage, 8.4); near("P2", b.Damage, 8.4); near("speed", b.MoveSpeed, 1.1)
  W.evals = 0; W.tick(60); eq("evaluations while nothing changes", W.evals, 0)
end
function T.unknown_stat_does_not_swallow_the_others()
  local p = W.player { seed = 3 }; newRun(p)
  um:SetItemMultiplier(p, 1, "damage", 2); um:SetItemAddition(p, 2, "Luck", 3); um:SetItemMultiplier(p, 3, "Damage", 2); pm:SetMultiplier(p, 1, "speed", 2); pm:SetMultiplier(p, 1, "Speed", 1.5); W.tick(2)
  near("luck", p.Luck, 3); near("damage", p.Damage, 7); near("speed", p.MoveSpeed, 1.5)
end

---------------------------------------------------------------- player slots
function T.slot_belongs_to_one_player()
  local a, b = W.player { seed = 1 }, W.player { seed = 2, index = 1 }; newRun(a, b); pm:SetMultiplier(a, "x", "Damage", 2); W.tick(2); evaluate(b)
  eq("slots", StatsAPI:GetPlayerSlot(a) .. " " .. StatsAPI:GetPlayerSlot(b), "0 1"); near("P1", a.Damage, 7); near("P2", b.Damage, 3.5)
end
function T.slot_survives_a_character_change()
  local a, flipped = W.player { seed = 1, type = 29 }, W.player { seed = 2, type = 38 }; newRun(a); pm:SetMultiplier(a, "x", "Damage", 2); W.tick(2)
  W.setPlayers(flipped); evaluate(flipped); near("other body", flipped.Damage, 7)
  flipped._type = 0; evaluate(flipped); near("other character", flipped.Damage, 7)
end
function T.slot_of_a_body_that_is_not_listed()
  local a, b = W.player { seed = 1 }, W.player { seed = 2, type = 16 }; b._sub = W.player { seed = 3, type = 17 }; a._flip = W.player { seed = 4 }; newRun(a, b)
  eq("The Soul", StatsAPI:GetPlayerSlot(b._sub), 1); eq("hidden Lazarus", StatsAPI:GetPlayerSlot(a._flip), W.rgon and 0 or nil); eq("stranger", StatsAPI:GetPlayerSlot(W.player { seed = 5 }), nil)
end
function T.slots_return_only_to_their_own_run()
  local p = W.player { seed = 1 }; newRun(p); pm:SetAddition(p, "x", "Damage", 2); W.tick(1); W.exit(true)
  p = W.player { seed = 1 }; W.start(true, p); W.tick(1); near("same run", p.Damage, 5.5); W.exit(true)
  p = W.player { seed = 8 }; W.start(true, p); W.tick(1); near("another run", p.Damage, 3.5)
end

---------------------------------------------------------------- HUD, tools, small things
function T.achievement_check_is_per_run_and_free()
  W.reads = 0; local function y(seed, blocked) W.disallowed = blocked; newRun(W.player { seed = seed, type = PlayerType.PLAYER_CAIN }); W.tick(3); W.exit(true); return tonumber(hud():match("@[%d.]+,([%d.]+)")) end
  eq("open", y(1, false), 109); eq("blocked", y(2, true), 125); eq("open again", y(3, false), 109)
  eq("numbers taken from the global generator", W.draws, 0); eq("entities", W.spawns, W.rgon and 0 or 3)
end
function T.hud_rows_return_after_a_reset_by_another_mod()
  local p = W.player { seed = 1 }; newRun(p); um:SetItemMultiplier(p, 1, "Damage", 2); W.tick(2); StatsAPI.stats.multiplierDisplay:ResetForNewGame(); W.tick(1); eq("row", hud():match("^x[%d.]+"), "x2.00")
end
function T.luamod_keeps_working()
  for _, hidden in ipairs({ false, true }) do
    boot(hidden); local p = W.player { seed = 9 }; newRun(p); um:SetItemMultiplier(p, 1, "Damage", 2); pm:SetMultiplier(p, 1, "Damage", 1.5); W.tick(1)
    local n = W.count(MC.MC_EVALUATE_CACHE, StatsAPI.mod); W.luamod(); eq("callbacks, package hidden " .. tostring(hidden), W.count(MC.MC_EVALUATE_CACHE, StatsAPI.mod), n)
    evaluate(p); near("damage", p.Damage, 10.5); W.tick(1)
    eq("damage utils", type(StatsAPI.DamageUtils.isSelfInflictedDamage), "function"); eq("vanilla table", type(StatsAPI.VanillaMultipliers), "table"); W.exit(true)
  end
end
function T.queue_only_runs_in_debug_mode()
  newRun(W.player { seed = 1 }); W.exit(true); newRun(W.player { seed = 2 }); W.reads = 0; W.disk[1] = W.disk[1] .. "\n__SAPIQ__CMD|luamod statsapi"; W.tick(300)
  eq("reads", W.reads, 0); eq("command", W.executed, nil); W.run(MC.MC_EXECUTE_CMD, "statutils_debug", "")
  W.disk[1] = W.disk[1] .. "\n__SAPIQ__CMD|luamod statsapi"; W.tick(30); eq("command in debug mode", W.executed, "luamod statsapi")
end
function T.version_matches_metadata() eq("version", StatsAPI.VERSION, FILES.metadata:match("<version>([^<]+)")) end
function T.apply_stat_multiplier_applies()
  local p = W.player { seed = 1 }; newRun(p); um:ApplyStatMultiplier(p, "Damage", 2); near("damage", p.Damage, 7); um:ApplyStatMultiplier(p, "FireDelay", 0.5); near("fire delay", p.MaxFireDelay, 5); um:ApplyStatMultiplier(p, "typo", 2)
  evaluate(p); near("next evaluation", p.Damage, 3.5)
end
function T.remove_multiplier_clears_the_source()
  local p = W.player { seed = 1 }; newRun(p); um:SetItemMultiplier(p, "k", "Damage", 2); um:SetItemAddition(p, "k", "Damage", 5); um:SetItemAdditiveMultiplier(p, "k", "Damage", 1.5); um:RemoveItemMultiplier(p, "k", "Damage"); W.tick(1); near("damage", p.Damage, 3.5)
end
function T.readme_examples_run()
  for name, text in pairs(FILES.readme) do
    eq(name .. " names a function that does not exist", text:find("GetPlayerNum()", 1, true), nil)
    local examples = 0
    for code in text:gmatch("```lua\n(.-)```") do
      examples = examples + 1; boot(); Isaac.GetItemIdByName = function() return 777 end
      local p = W.player { seed = 1 }; newRun(p); player, ITEM_KEY = p, "key"
      local realPrint = print; print = function() end; local ok, err = pcall(assert((load(code, name)))); print = realPrint; eq(name .. " example " .. examples .. " " .. tostring(err), ok, true)
      if code:find("AddCallback", 1, true) then
        W.log = {}; p._items[777] = 2; evaluate(p); W.tick(3)
        local expected = code:find('"Damage"', 1, true) and p.Damage / (3.5 * 1.44) or (30 / (p.MaxFireDelay + 1)) / (30 / 11 + 0.6)
        near(name .. " example " .. examples .. " effect", expected, 1); eq("errors", table.concat(W.log, "\n"):find("ERROR"), nil)
        p._items[777] = nil; evaluate(p); W.tick(3); near("item gone", p.Damage, 3.5); near("item gone", p.MaxFireDelay, 10)
      end
    end
    player, ITEM_KEY = nil, nil; eq(name .. " has examples", examples > 4, true)
  end
end

local out, names = {}, {}
for name in pairs(T) do names[#names + 1] = name end
table.sort(names)
for _, name in ipairs(names) do
  local wrong = {}
  eq = function(what, got, want) if got ~= want then wrong[#wrong + 1] = what .. ": got " .. tostring(got) .. ", want " .. tostring(want) end end
  W.disk, W.slot, W.spawns, W.draws, W.disallowed, W.log, W.executed, W.noInitEvent, W.startSeed, W.drawn = {}, 1, 0, 0, false, {}, nil, nil, nil, {}
  local ok, err = pcall(function() boot(); T[name]() end)
  if not ok then wrong[#wrong + 1] = "error: " .. tostring(err) end
  for _, line in ipairs(W.log) do if line:find("ERROR", 1, true) and not name:find("finite") and not name:find("broken") then wrong[#wrong + 1] = line end end
  out[#out + 1] = (#wrong == 0 and "ok   " or "FAIL ") .. name .. (#wrong > 0 and "\n       " .. table.concat(wrong, "\n       ") or "")
end
return table.concat(out, "\n")
