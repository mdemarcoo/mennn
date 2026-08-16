-- ============================================================
-- VINTAGE MATCHES — server/admin.lua
-- Comandos de administración (ACE + lista de identificadores).
-- ============================================================

local function IsAdmin(source)
    if source == 0 then return true end -- consola

    if Config.Admin.acePermission and Config.Admin.acePermission ~= ""
        and IsPlayerAceAllowed(source, Config.Admin.acePermission) then
        return true
    end

    if Config.Admin.identifiers and #Config.Admin.identifiers > 0 then
        local id = VM.GetIdentifier(GetPlayerIdentifiers(source) or {})
        for _, v in ipairs(Config.Admin.identifiers) do
            if v == id then return true end
        end
    end

    return false
end

local function SendLines(source, lines)
    if #lines == 0 then
        if source == 0 then
            print("^4[vintage_matches]^0 No hay partidas activas.")
        else
            VM.Notify(source, "No hay partidas activas.")
        end
        return
    end
    for _, l in ipairs(lines) do
        if source == 0 then
            print("^4[vintage_matches]^0 " .. l)
        else
            VM.Notify(source, l, "admin")
        end
    end
end

-- /matchlist
RegisterCommand(Config.Admin.commands.list, function(source)
    if not IsAdmin(source) then
        VM.Notify(source, "No tienes permisos de administración.")
        return
    end
    local lines = {}
    for id, m in pairs(VM.Matches) do
        lines[#lines + 1] = ("#%d | %s | %s | %d/%d | %s | creada por %s")
            :format(m.id, Config.Modes[m.mode].label, Config.Maps[m.map].label,
                #m.players, m.maxPlayers, m.status, m.createdByName or "?")
    end
    SendLines(source, lines)
end, false)

-- /matchcancel [id]
RegisterCommand(Config.Admin.commands.cancel, function(source, args)
    if not IsAdmin(source) then
        VM.Notify(source, "No tienes permisos de administración.")
        return
    end
    local id = tonumber(args[1])
    if not id then
        VM.Notify(source, "Uso: /" .. Config.Admin.commands.cancel .. " [id]")
        return
    end
    local match = VM.Matches[id]
    if not match then
        VM.Notify(source, "La partida #" .. id .. " no existe.")
        return
    end
    VM.DestroyMatch(match, "admin-cancel")
    VM.Log("info", ("Partida #%d cancelada por administrador (src %s)"):format(id, tostring(source)))
end, false)

-- /matchkick [id] [playerId]
RegisterCommand(Config.Admin.commands.kick, function(source, args)
    if not IsAdmin(source) then
        VM.Notify(source, "No tienes permisos de administración.")
        return
    end
    local id = tonumber(args[1])
    local playerId = tonumber(args[2])
    if not id or not playerId then
        VM.Notify(source, "Uso: /" .. Config.Admin.commands.kick .. " [id] [playerId]")
        return
    end
    local match = VM.Matches[id]
    if not match or not match.players[playerId] then
        VM.Notify(source, "Jugador o partida no encontrados.")
        return
    end
    VM.ForceLeave(playerId, "Expulsado por un administrador.")
    VM.Notify(source, ("Jugador %s expulsado de la partida #%d"):format(playerId, id))
    VM.Log("info", ("Jugador %s expulsado de la partida #%d por administrador"):format(playerId, id))
end, false)

-- /matchforceend [id]
RegisterCommand(Config.Admin.commands.forceend, function(source, args)
    if not IsAdmin(source) then
        VM.Notify(source, "No tienes permisos de administración.")
        return
    end
    local id = tonumber(args[1])
    if not id then
        VM.Notify(source, "Uso: /" .. Config.Admin.commands.forceend .. " [id]")
        return
    end
    local match = VM.Matches[id]
    if not match then
        VM.Notify(source, "La partida #" .. id .. " no existe.")
        return
    end
    if match.status == "ended" then
        VM.Notify(source, "La partida ya ha terminado.")
        return
    end
    local winner = (match.score.A >= match.score.B) and "A" or "B"
    if match.status == "live" then
        VM.EndRound(match, winner)
    else
        VM.EndMatch(match, winner)
    end
    VM.Log("info", ("Partida #%d forzada a terminar por administrador (ganador %s)"):format(id, winner))
end, false)

-- /matchdebug
RegisterCommand(Config.Admin.commands.debug, function(source)
    if not IsAdmin(source) then
        VM.Notify(source, "No tienes permisos de administración.")
        return
    end
    local lines = { "Bucket actual del jugador: " .. tostring(GetPlayerRoutingBucket(source)) }
    local buckets = {}
    for b in pairs(VM.BucketInUse) do buckets[#buckets + 1] = tostring(b) end
    table.sort(buckets)
    lines[#lines + 1] = "Buckets en uso: " .. (#buckets > 0 and table.concat(buckets, ", ") or "ninguno")
    lines[#lines + 1] = "Siguiente bucket: " .. tostring(VM.NextBucket)
    for id, m in pairs(VM.Matches) do
        lines[#lines + 1] = ("#%d | bucket %d | %s | A:%d B:%d | score %d-%d | ronda %d")
            :format(m.id, m.bucket, m.status, #m.teams.A, #m.teams.B, m.score.A, m.score.B, m.round)
    end
    SendLines(source, lines)
end, false)
