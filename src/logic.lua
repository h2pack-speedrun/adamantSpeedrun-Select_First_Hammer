local module = {}

function module.localizeHammerLabels(weaponDrawOrder, hammerDataByWeapon)
    for _, weaponName in ipairs(weaponDrawOrder) do
        local hammerData = hammerDataByWeapon[weaponName]
        for _, internalString in ipairs(hammerData.values) do
            if internalString ~= "" then
                local traitData = TraitData and TraitData[internalString] or nil
                local textKey = traitData and traitData.Name or internalString
                local localizedName = game.GetDisplayName({ Text = textKey })
                hammerData.displayValues[internalString] = localizedName or internalString
            end
        end
    end
end

function module.getEquippedAspect()
    return CurrentRun and CurrentRun.Hero
        and CurrentRun.Hero.SlottedTraits and CurrentRun.Hero.SlottedTraits.Aspect
        or "BaseStaffAspect"
end

local hasForcedHammerThisRun = false

-- Returns nil when there is nothing to force. Aspects outside the catalog (e.g. modded aspects that are
-- not in the weapon upgrade screen) have no storage alias, so they are skipped before reading settings.
local function resolveDesiredHammer(hammerDataByAspect, runtime, aspectName)
    local hammerData = hammerDataByAspect[aspectName]
    if hammerData == nil then
        return nil
    end
    local value = runtime.data.read(aspectName)
    if value == nil or value == "" or not hammerData.valueIndex[value] then
        return nil
    end
    return value
end

function module.registerHooks(moduleRef, hammerDataByAspect)
    moduleRef.hooks.wrap("StartNewRun", function(host, _, baseFunc, prevRun, args)
        if host.isEnabled() then
            hasForcedHammerThisRun = false
        end
        return baseFunc(prevRun, args)
    end)

    moduleRef.hooks.wrap("SetTraitsOnLoot", function(host, runtime, baseFunc, lootData, args)
        baseFunc(lootData, args)

        if not host.isEnabled() then return end
        if lootData.Name ~= "WeaponUpgrade" or hasForcedHammerThisRun then return end

        local desiredHammer = resolveDesiredHammer(hammerDataByAspect, runtime, module.getEquippedAspect())
        if desiredHammer == nil then return end

        local traitData = TraitData[desiredHammer]
        if traitData and IsTraitEligible(traitData, args) then
            lootData.UpgradeOptions = {
                { ItemName = desiredHammer, Type = "Trait" }
            }
        end
    end)

    moduleRef.hooks.wrap("AddTraitToHero", function(host, runtime, baseFunc, args)
        args = args or {}
        if not host.isEnabled() then return baseFunc(args) end

        local traitName = args.TraitData and args.TraitData.Name
        if traitName then
            local desiredHammer = resolveDesiredHammer(hammerDataByAspect, runtime, module.getEquippedAspect())
            if desiredHammer == traitName then
                hasForcedHammerThisRun = true
            end
        end

        return baseFunc(args)
    end)
end

function module.attach(moduleRef, hammerDataByAspect)
    module.registerHooks(moduleRef, hammerDataByAspect)
end

return module
