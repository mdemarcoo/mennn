-- ============================================================
-- VINTAGE MATCHES — server/logging.lua
-- Logs en consola + webhook opcional de Discord (solo servidor).
-- El webhook se lee con GetConvar('vintage_webhook', '').
-- ============================================================

function VM.Log(level, msg)
    if not Config.Logging or Config.Logging.enabled == false then return end
    local prefix = "^4[vintage_matches]^0 "
    if level == "error" then
        prefix = "^1[vintage_matches][ERROR]^0 "
    elseif level == "warn" then
        prefix = "^3[vintage_matches][WARN]^0 "
    end
    print(prefix .. tostring(msg))
end

function VM.Webhook(text, fields, color)
    local url = GetConvar('vintage_webhook', '')
    if url == '' then return end

    local embed = {
        title       = "Vintage Matches",
        description = tostring(text),
        color       = color or 15770345, -- 0xF0B429
        timestamp   = os.date("!%Y-%m-%dT%H:%M:%SZ"),
    }
    if fields then embed.fields = fields end

    local payload = json.encode({ embeds = { embed } })
    PerformHttpRequest(url, function() end, "POST", payload, {
        ["Content-Type"] = "application/json",
    })
end

-- Helper: aviso + log + webhook para eventos importantes
function VM.EventLog(title, lines)
    local text = table.concat(lines, "\n")
    VM.Log("info", title .. "\n" .. text)
    local fields = {}
    for i, line in ipairs(lines) do
        fields[#fields + 1] = { name = "", value = line, inline = false }
    end
    VM.Webhook(title, fields)
end
