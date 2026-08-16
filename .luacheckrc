-- luacheck: https://github.com/lunarmodules/luacheck
std = "lua51"
max_line_length = false
unused_args = false

globals = {
    -- Recurso
    "Config", "VM",

    -- Citizen / runtime
    "CreateThread", "Wait", "SetTimeout", "Citizen",
    "print", "json", "GetConvar",

    -- Jugadores / peds / entidades
    "GetPlayerIdentifiers", "GetPlayerName", "GetPlayerPed", "GetPlayerFromPed",
    "GetPlayerFromServerId", "GetPlayerName",
    "IsPlayerAceAllowed", "SetPlayerRoutingBucket", "SetPlayerInvincible",
    "GetEntityCoords", "SetEntityCoords", "SetEntityHeading", "SetEntityCollision",
    "FreezeEntityPosition", "SetEntityHealth", "GetEntityHealth", "GetEntityHeading",
    "DoesEntityExist", "ClearPedTasksImmediately", "RemoveAllPedWeapons",
    "GiveWeaponToPed", "GetHashKey", "GetVehiclePedIsIn", "TaskLeaveVehicle",
    "DeleteEntity", "GetPedArmour", "SetPedArmour",

    -- Eventos / recursos
    "RegisterNetEvent", "RegisterCommand", "AddEventHandler", "TriggerClientEvent",
    "GetCurrentResourceName", "LoadResourceFile", "GetResourceState", "exports",
    "PerformHttpRequest",

    -- Cliente
    "PlayerPedId", "SetNuiFocus", "RegisterNUICallback", "SendNUIMessage",
    "SetCurrentPedWeapon", "GetCurrentPedWeapon", "GetAmmoInPedWeapon",
    "NetworkSetInSpectatorMode", "DisableControlAction", "IsControlJustPressed",
    "GetPlayerPed",

    -- oxmysql
    "MySQL",
}
