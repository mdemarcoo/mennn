-- ============================================================
-- VINTAGE MATCHES — server/discord.lua
-- Avatar de Discord obtenido SOLO desde el servidor.
-- El bot token se lee con GetConvar('vintage_discord_token', '')
-- y NUNCA se envía al cliente / NUI.
-- Caché: memoria + MySQL (TTL Config.Discord.cacheTime).
-- ============================================================

Discord = {}

-- Devuelve la URL del avatar si es válida y reciente; si no, la
-- consulta a la API y la guarda. Nunca expone el Discord ID al cliente.
function Discord.EnsureAvatar(player)
    local token = GetConvar('vintage_discord_token', '')
    if token == '' then return end
    if not player.discordId then return end

    local now = os.time()

    -- Caché en memoria
    local mem = VM.AvatarCache[player.identifier]
    if mem and (now - mem.t) < Config.Discord.cacheTime then
        player.avatar = mem.url
        return
    end

    -- Caché en BD (solo si el discord_id coincide)
    local row = DB.GetPlayer(player.identifier)
    if row and row.discord_avatar and row.discord_id == player.discordId
        and (now - (row.avatar_updated or 0)) < Config.Discord.cacheTime then
        player.avatar = row.discord_avatar
        VM.AvatarCache[player.identifier] = { url = row.discord_avatar, t = now }
        return
    end

    -- Consulta a la API de Discord
    PerformHttpRequest(Config.Discord.apiBase .. "/users/" .. player.discordId,
        function(status, data)
            if status ~= 200 or not data then return end
            local ok, parsed = pcall(json.decode, data)
            if not ok or not parsed or not parsed.avatar then return end

            local ext = (string.sub(parsed.avatar, 1, 2) == "a_") and "gif" or "png"
            local url = ("https://cdn.discordapp.com/avatars/%s/%s.%s?size=%d")
                :format(player.discordId, parsed.avatar, ext, Config.Discord.avatarSize)

            player.avatar = url
            VM.AvatarCache[player.identifier] = { url = url, t = os.time() }
            DB.UpsertAvatar(player.identifier, player.discordId, url)
            TriggerClientEvent('vintage:self', player.source, {
                name   = player.name,
                avatar = url,
            })
        end,
        "GET", "",
        {
            ["Authorization"] = "Bot " .. token,
            ["Content-Type"]  = "application/json",
        }
    )
end

return Discord
