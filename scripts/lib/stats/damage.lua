StatsAPI.stats = StatsAPI.stats or {}
StatsAPI.stats.damage = StatsAPI.stats.damage or {}

-- Tear poison damage is the damage value the game uses for poison/burn ticks and
-- other damage-scaled effects such as blue flies. The game recomputes it together
-- with player.Damage on every CACHE_DAMAGE evaluation, so it is always derived from
-- the current value. Never cache a "base" value: that pins poison damage and hides
-- every later damage change.

-- When minDamage clamps the damage result, poison follows the change that was
-- actually applied to damage instead of the requested one.
local function getEffectiveMultiplier(baseDamage, rawDamage, newDamage, multiplier)
    if newDamage ~= rawDamage and baseDamage > 0 then
        return newDamage / baseDamage
    end
    return multiplier
end

local function getEffectiveAddition(baseDamage, rawDamage, newDamage, addition)
    if newDamage ~= rawDamage then
        return newDamage - baseDamage
    end
    return addition
end

local function applyPoisonDamage(player, multiplier, addition)
    if not StatsAPI.stats.damage.supportsTearPoisonAPI(player) then return end

    local currentPoisonDamage = player:GetTearPoisonDamage()
    local mult = type(multiplier) == "number" and multiplier or 1.0
    local add = type(addition) == "number" and addition or 0
    if mult == 1.0 and add == 0 then
        -- Nothing to apply: keep the game-computed value untouched
        return currentPoisonDamage
    end

    local newPoisonDamage = math.max(0, (currentPoisonDamage + add) * mult)
    player:SetTearPoisonDamage(newPoisonDamage)
    return newPoisonDamage
end

function StatsAPI.stats.damage.applyMultiplier(player, multiplier, minDamage, showDisplay)
    if not player then
        StatsAPI.printError("Player not found in StatsAPI.stats.damage.applyMultiplier")
        return
    end

    local baseDamage = player.Damage
    local rawDamage = baseDamage * multiplier
    local newDamage = rawDamage

    if minDamage then
        newDamage = math.max(minDamage, newDamage)
    end

    player.Damage = newDamage
    StatsAPI.stats.damage.applyPoisonDamageMultiplier(player,
        getEffectiveMultiplier(baseDamage, rawDamage, newDamage, multiplier))
    return newDamage
end

function StatsAPI.stats.damage.applyMultiplierScaled(player, multiplier, minDamage, showDisplay)
    if not player then
        StatsAPI.printError("Player not found in StatsAPI.stats.damage.applyMultiplierScaled")
        return
    end

    local vanillaMultiplier = 1.0
    if StatsAPI.VanillaMultipliers and StatsAPI.VanillaMultipliers.GetPlayerDamageMultiplier then
        vanillaMultiplier = StatsAPI.VanillaMultipliers:GetPlayerDamageMultiplier(player)
    end

    local scaledMultiplier = multiplier * vanillaMultiplier
    local baseDamage = player.Damage
    local rawDamage = baseDamage * scaledMultiplier
    local newDamage = rawDamage

    if minDamage then
        newDamage = math.max(minDamage, newDamage)
    end

    player.Damage = newDamage
    StatsAPI.stats.damage.applyPoisonDamageMultiplier(player,
        getEffectiveMultiplier(baseDamage, rawDamage, newDamage, scaledMultiplier))

    StatsAPI.printDebug(string.format("[Damage] MultiplierScaled: %.2fx * %.2fx (vanilla) = %.2fx -> Total: %.2f",
        multiplier, vanillaMultiplier, scaledMultiplier, newDamage))

    return newDamage, scaledMultiplier
end

function StatsAPI.stats.damage.applyAddition(player, addition, minDamage)
    if not player then return end

    local baseDamage = player.Damage
    local rawDamage = baseDamage + addition
    local newDamage = rawDamage

    if minDamage then
        newDamage = math.max(minDamage, newDamage)
    end

    player.Damage = newDamage
    StatsAPI.stats.damage.applyPoisonDamageAddition(player,
        getEffectiveAddition(baseDamage, rawDamage, newDamage, addition))
    return newDamage
end

function StatsAPI.stats.damage.applyAdditionScaled(player, addition, minDamage)
    if not player then return end

    local vanillaMultiplier = 1.0
    if StatsAPI.VanillaMultipliers and StatsAPI.VanillaMultipliers.GetPlayerDamageMultiplier then
        vanillaMultiplier = StatsAPI.VanillaMultipliers:GetPlayerDamageMultiplier(player)
    end

    local scaledAddition = addition * vanillaMultiplier
    local baseDamage = player.Damage
    local rawDamage = baseDamage + scaledAddition
    local newDamage = rawDamage

    if minDamage then
        newDamage = math.max(minDamage, newDamage)
    end

    player.Damage = newDamage
    StatsAPI.stats.damage.applyPoisonDamageAddition(player,
        getEffectiveAddition(baseDamage, rawDamage, newDamage, scaledAddition))

    StatsAPI.printDebug(string.format("[Damage] AdditionScaled: %.2f * %.2fx (vanilla) = %.2f -> Total: %.2f",
        addition, vanillaMultiplier, scaledAddition, newDamage))

    return newDamage, scaledAddition
end

function StatsAPI.stats.damage.applyPoisonDamageMultiplier(player, multiplier)
    if not player then return end
    return applyPoisonDamage(player, multiplier, 0)
end

function StatsAPI.stats.damage.applyPoisonDamageAddition(player, addition)
    if not player then return end
    return applyPoisonDamage(player, 1.0, addition)
end

function StatsAPI.stats.damage.applyPoisonDamageCombined(player, multiplier, addition)
    if not player then return end
    return applyPoisonDamage(player, multiplier, addition)
end

function StatsAPI.stats.damage.supportsTearPoisonAPI(player)
    return player and type(player.GetTearPoisonDamage) == "function" and type(player.SetTearPoisonDamage) == "function"
end

return StatsAPI.stats.damage
