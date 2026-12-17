local vehiclefuel = {}

---Each fuel script has its own way to be told a vehicle's fuel. The bridge asks all of them the same question, so the
---only difference is this table: the provider name (as written in settings/auto_detect.lua) and what to call.
local function exportSetter(resource, method)
    return function(vehicle, amount)
        local fuelExports = exports[resource]
        fuelExports[method](fuelExports, vehicle, amount)
    end
end

---Providers that keep a fuel type on the vehicle (petrol grades, diesel...) take it as a third argument. The others ignore
---it, so a caller can always pass one and `vehiclefuel.supportsTypes` says whether it will be used.
local typedSetters = {
    ti_fuel = function(vehicle, amount, fuelType)
        exports.ti_fuel:setFuel(vehicle, amount + 0.0, fuelType)
    end,
}

local typedGetters = {
    ti_fuel = function(vehicle)
        return exports.ti_fuel:getFuel(vehicle)
    end,
}

local setters = {
    internal = function(vehicle, amount)
        SetVehicleFuelLevel(vehicle, amount + 0.0)
    end,
    ox_fuel = function(vehicle, amount)
        SetVehicleFuelLevel(vehicle, amount + 0.0)
        if NetworkGetEntityIsNetworked(vehicle) then Entity(vehicle).state.fuel = amount end
    end,
    LegacyFuel = exportSetter('LegacyFuel', 'SetFuel'),
    ['Renewed-Fuel'] = exportSetter('renewed-fuel', 'SetFuel'),
    ['cdn-fuel'] = exportSetter('cdn-fuel', 'SetFuel'),
    lc_fuel = exportSetter('lc_fuel', 'SetFuel'),
    okokGasStation = exportSetter('okokGasStation', 'SetFuel'),
    ['ps-fuel'] = exportSetter('ps-fuel', 'SetFuel'),
    ['qb-fuel'] = exportSetter('qb-fuel', 'SetFuel'),
    ['qs-fuelstations'] = exportSetter('qs-fuelstations', 'SetFuel'),
    rcore_fuel = exportSetter('rcore_fuel', 'SetVehicleFuel'),
    -- whip_fuel's tank is a vehicle stat only the server writes, so a client call asks the bridge host's server side.
    whip_fuel = function(vehicle, amount)
        if not NetworkGetEntityIsNetworked(vehicle) then return end
        TriggerServerEvent('Newb_Bridge:server:whipFuelRequested', NetworkGetNetworkIdFromEntity(vehicle), amount)
    end,
}

local provider = Config.Providers and Config.Providers.vehiclefuel
local applyFuel = typedSetters[provider] or setters[provider]

if not applyFuel then
    print(("^3[Newb_Bridge] Module 'vehiclefuel' has no client implementation for provider '%s'. Add it to the setters table in modules/vehiclefuel/client.lua, or pick a supported provider in settings/bridge_resources.lua (options are listed in settings/auto_detect.lua).^0"):format(tostring(provider)))
    return
end

---Whether the active fuel script keeps a fuel type. When false, `fuelType` is ignored and `get` returns no type.
vehiclefuel.supportsTypes = typedSetters[provider] ~= nil

---@param vehicle number
---@param amount number 0 to 100
---@param fuelType? string only used when `supportsTypes` is true, the provider's own name for it (for example "RON91")
function vehiclefuel.set(vehicle, amount, fuelType)
    if not vehicle or vehicle == 0 or not DoesEntityExist(vehicle) then return end
    amount = tonumber(amount)
    if not amount then return end

    applyFuel(vehicle, amount, fuelType)
end

---@param vehicle number
---@return number? level 0 to 100
---@return string? fuelType nil unless `supportsTypes` is true
function vehiclefuel.get(vehicle)
    if not vehicle or vehicle == 0 or not DoesEntityExist(vehicle) then return end

    local typedGetter = typedGetters[provider]
    if typedGetter then return typedGetter(vehicle) end

    local level = NetworkGetEntityIsNetworked(vehicle) and Entity(vehicle).state.fuel or nil
    return type(level) == 'number' and level or GetVehicleFuelLevel(vehicle)
end

if bridge.isHost then
    local function handleFuelSet(netId, amount, fuelType)
        if source ~= 65535 then return end
        vehiclefuel.set(NetworkGetEntityFromNetworkId(netId), amount, fuelType)
    end

    RegisterNetEvent('Newb_Bridge:client:fuelSet', handleFuelSet)
    RegisterNetEvent('Newb_Bridge:client:setFuel', handleFuelSet) -- deprecated 2026-12-17: use Newb_Bridge:client:fuelSet
end

return vehiclefuel
