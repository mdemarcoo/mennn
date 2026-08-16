-- ============================================================
-- VINTAGE MATCHES — server/main.lua
-- Estado global de jugadores, identidad (Steam/licencia),
-- arranque del recurso y limpieza.
-- ============================================================

VM = {}

VM.Players = {}      -- source -> player info (identidad + matchId)
VM.AvatarCache = {}  -- identifier -> { url, t }
VM.Matches = {}
VM.MatchCounter = 0
VM.BucketInUse = {}
VM.NextBucket = Config.BucketStart or 1001

-- Identificador persistente preferido: steam -> license -> fivem -> ip
function VM.GetIdentifier(identifiers)
    local order = { "steam:", "license:", "fivem:", "ip:" }
    for _, prefix in ipairs(order) do
        for _, id in ipairs(identifiers) do
            if string.sub(id, 1, #prefix) == prefix then
                return id
            end
        end
    end
    return "unknown:" .. tostring(identifiers[1] or "0")
end

function VM.GetDiscordId(identifiers)
    for _, id in ipairs(identifiers) do
        if string.sub(id, 1, 8) == "discord:" then
            return string.sub(id, 9)
        end
    end
    return nil
end

function VM.GetName(source)
    local name = GetPlayerName(source)
    if not name or name == "" then
        return Config.Identity.fallbackName or "Jugador"
    end
    return name
end

function VM.Notify(source, msg, ntype)
    TriggerClientEvent('vintage:notify', source, msg, ntype or "info")
end

-- Registra (o devuelve) la ficha del jugador. La carga de BD/avatar
-- es asíncrona; el nombre y avatar se refrescan con 'vintage:self'.
function VM.EnsurePlayer(source)
    if VM.Players[source] then
        return VM.Players[source]
    end

    local identifiers = GetPlayerIdentifiers(source) or {}
    local player = {
        source     = source,
        identifier = VM.GetIdentifier(identifiers),
        name       = VM.GetName(source),
        discordId  = VM.GetDiscordId(identifiers),
        avatar     = nil,
        matchId    = nil,
        xp         = 0,
        level      = 1,
    }
    VM.Players[source] = player

    CreateThread(function()
        -- Persistencia / identidad
        local row = DB.GetPlayer(player.identifier)
        if row then
            if row.name and row.name ~= "" then
                player.name = row.name
            end
            player.xp = tonumber(row.xp) or 0
            player.level = math.floor(player.xp / (Config.XP.perLevel or 300)) + 1
            if row.discord_id ~= player.discordId then
                -- El ID de Discord cambió: refrescar avatar
                player.avatar = nil
                DB.UpsertIdentity(player.identifier, player.name, player.discordId)
            else
                player.avatar = row.discord_avatar or nil
            end
        else
            DB.UpsertIdentity(player.identifier, player.name, player.discordId)
        end

        -- Avatar de Discord (solo servidor)
        if player.discordId and not player.avatar then
            Discord.EnsureAvatar(player)
        end
        if not player.avatar then
            player.avatar = Config.Identity.fallbackAvatar
            if player.avatar == "" then player.avatar = nil end
        end

        -- Nombre vía framework (opcional)
        local fwName = VM.Framework.GetName(source)
        if fwName then
            player.name = fwName
        end

        TriggerClientEvent('vintage:self', source, {
            name   = player.name,
            avatar = player.avatar,
            xp     = player.xp,
            level  = player.level,
        })
    end)

    return player
end

-- ------------------------------------------------------------
-- Eventos de ciclo de vida
-- ------------------------------------------------------------
AddEventHandler('playerJoining', function()
    local source = source
    VM.EnsurePlayer(source)
end)

AddEventHandler('playerDropped', function(reason)
    local source = source
    local p = VM.Players[source]
    if p and p.matchId then
        VM.LeaveMatch(source, "drop")
    end
    VM.Players[source] = nil
end)

AddEventHandler('onResourceStart', function(res)
    if res ~= GetCurrentResourceName() then return end
    DB.Init()
    VM.Log("info", "Recurso iniciado. Escribe /" .. Config.OpenCommand .. " para abrir el menú.")
end)

AddEventHandler('onResourceStop', function(res)
    if res ~= GetCurrentResourceName() then return end
    local sources = {}
    for src in pairs(VM.Players) do
        sources[#sources + 1] = src
    end
    for _, src in ipairs(sources) do
        if VM.GetMatchByPlayer(src) then
            VM.LeaveMatch(src, "resource stop")
        end
        SetPlayerRoutingBucket(src, Config.DefaultBucket)
    end
    VM.Matches = {}
end)

-- ------------------------------------------------------------
-- Exports (para otros recursos)
-- ------------------------------------------------------------
exports('IsPlayerInMatch', function(source)
    return VM.IsInMatch(source)
end)

exports('GetMatchInfo', function(source)
    local match = VM.GetMatchByPlayer(source)
    if not match then return nil end
    return VM.GetMatchState(match)
end)
