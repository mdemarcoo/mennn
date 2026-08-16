# VINTAGE MATCHES

Recurso **standalone** para FiveM de matchmaking competitivo PvP: `1V1`, `2V2`, `3V3` y `4V4`.

Incluye lobby con elección manual de equipo, sistema READY, rondas reales, countdown `3/2/1/YA`, spectate, routing buckets independientes por partida, ranking, estadísticas, temporadas, logs y administración. Todo con interfaz NUI (HTML/CSS/JS) y persistencia **oxmysql/MySQL**.

> **No es una demo.** La lógica de partidas, rondas, muertes, equipos, victorias, XP y recompensas se valida en servidor.

---

## 1. Instalación

1. Copia la carpeta dentro de tu servidor, exactamente con esta ruta:

   ```
   resources/[vintage]/vintage_matches
   ```

   ```bash
   # desde la raíz del servidor
   mkdir -p resources/[vintage]
   # copia la carpeta vintage_matches dentro de resources/[vintage]/
   ```

2. Añade la línea al `server.cfg` **después** de `oxmysql`:

   ```cfg
   ensure oxmysql
   ensure vintage_matches
   ```

3. Reinicia el recurso o el servidor:

   ```cfg
   refresh
   ensure vintage_matches
   ```

---

## 1.1 Estructura del recurso

```
vintage_matches/
├── fxmanifest.lua          # manifiesto del recurso
├── config.lua              # toda la configuración (compartida)
├── .luacheckrc             # lint de Lua (opcional)
├── server/
│   ├── main.lua            # identidad de jugadores, arranque/limpieza
│   ├── db.lua              # capa de persistencia (oxmysql/MySQL)
│   ├── discord.lua         # avatar de Discord (solo servidor, con caché)
│   ├── framework.lua       # adaptador ESX/QBCore (opcional)
│   ├── logging.lua         # logs en consola + webhook de Discord
│   ├── admin.lua           # comandos de administración
│   └── matches.lua         # motor de matchmaking (validado en servidor)
├── client/
│   ├── main.lua            # puente NUI, comandos, equipamiento
│   └── spectate.lua        # modo espectador
├── web/                    # NUI
│   ├── index.html
│   ├── css/style.css
│   └── js/app.js
└── sql/
    └── vintage_matches.sql # esquema (se importa solo al arrancar)
```

---

## 2. Dependencias

- **[oxmysql](https://github.com/overextended/oxmysql)** — driver de MySQL. Debe estar instalado, configurado en `server.cfg` y arrancado **antes** de `vintage_matches`.
- No requiere ESX ni QBCore. Es **standalone**.

---

## 2.1 Framework (opcional): ESX / QBCore

El recurso es **standalone**: no requiere ESX ni QBCore para funcionar. Si tu servidor usa uno de estos frameworks y quieres que el **nombre de jugador** mostrado en el matchmaking sea el mismo que usa el resto del servidor (ej. nombre completo de personaje en QBCore), activa el adaptador:

```lua
Config.Framework = { mode = "auto" } -- "auto" | "esx" | "qbcore" | "standalone"
```

- `auto` → detecta ESX/QBCore si están cargados; si no, usa el nombre nativo de FiveM.
- El adaptador vive en `server/framework.lua` y **no mezcla lógica de matchmaking con lógica de framework**: solo expone `VM.Framework.GetName(source)`.
- Armas, identificadores y todo lo demás siguen gestionándose de forma nativa/standalone.

## 3. oxmysql

Configura oxmysql en tu `server.cfg`:

```cfg
set mysql_connection_string "mysql://user:password@localhost/tu_base_de_datos?charset=utf8mb4"
ensure oxmysql
```

---

## 4. SQL

El recurso **crea las tablas automáticamente** al arrancar. Si prefieres importarlas manualmente:

```bash
mysql -u root -p tu_base_de_datos < resources/[vintage]/vintage_matches/sql/vintage_matches.sql
```

Tablas creadas:

| Tabla | Uso |
|---|---|
| `vintage_players` | Identidad (Steam/Discord), XP y partidas totales |
| `vintage_player_stats` | Estadísticas históricas por modo |
| `vintage_seasons` | Temporadas |
| `vintage_season_stats` | Estadísticas por temporada |
| `vintage_matches` | Historial de partidas |
| `vintage_match_players` | Participación de cada jugador por partida |

---

## 5. server.cfg (ejemplo completo)

```cfg
# Base de datos
set mysql_connection_string "mysql://root:clave@localhost/fivem?charset=utf8mb4"
ensure oxmysql

# Discord (OPCIONAL): bot token para avatares — ver sección 10
set vintage_discord_token "AQUI_EL_TOKEN_DEL_BOT"

# Logs (OPCIONAL): webhook de Discord — ver sección 35
set vintage_webhook "https://discord.com/api/webhooks/ID/TOKEN"

ensure vintage_matches
```

---

## 6. `/matches`

Abre el menú principal (una ventana con pestañas: `JUGAR` | `CREAR MATCH` | `RANKING`). `/matches` también lo cierra (alterna).

- El menú **solo** se abre al ejecutar `/matches`. Al entrar al servidor no se muestra nada: ves el juego con normalidad y puedes moverte.
- El menú aparece centrado en pantalla y con el ratón habilitado para interactuar. Las pestañas cambian de sección: `JUGAR` (partidas disponibles), `CREAR MATCH` (configuración/lobby) y `RANKING` (top jugadores).
- `ESC` cierra el menú y te descongela al instante. El cierre se captura también desde Lua (no depende solo del navegador NUI).
- Al crear una partida **no sales de la sección CREAR MATCH**: el formulario se sustituye por el lobby de tu partida (equipos A/B, cambio de equipo, LISTO e **INICIAR MATCH**) dentro de la misma pestaña.
- Tu partida aparece automáticamente en **JUGAR** para que los demás la vean y pulsen **UNIRSE**. Al unirse alguien, aparece al instante en el lobby (el tuyo embebido o el suyo completo) y puede elegir equipo si hay espacio.
- El marcador superior (pill negro con `RONDA`) es el **HUD de partida**: aparece al empezar el countdown y desaparece al terminar la partida. No forma parte del menú.
- Si estás dentro del lobby de una partida y cierras la interfaz con `ESC`, `/matches` reabre el lobby de tu partida (no el menú).
- Configurable en `config.lua`: `Config.OpenCommand = "matches"`.

---

## 7. `/leave`

Sale de una partida **desde cualquier estado**: lobby, espera, READY, countdown, ronda, entre rondas, muerto, spectate o pantalla final.

- **Desde el lobby NO te teletransporta**: te elimina de la match, se cierra la interfaz y te quedas donde estabas. Si eres el creador, la match se elimina para todos. Si eres un jugador, solo sales tú.
- **Desde dentro del arena** (countdown/ronda): saca del routing bucket, te devuelve al bucket `0`, te devuelve a `Config.DefaultSpawn`, quita las armas del matchmaking y restaura tu estado anterior.

Si no estás en ninguna partida muestra: **"No estás en ninguna partida."**

Funciona aunque la NUI esté cerrada. Configurable: `Config.LeaveCommand = "leave"`.

---

## 8. Administración

Comandos (solo administradores, ver permisos en la sección 37):

| Comando | Descripción |
|---|---|
| `/matchlist` | Lista las partidas activas |
| `/matchcancel [id]` | Cancela y destruye una partida |
| `/matchkick [id] [playerId]` | Expulsa a un jugador de una partida |
| `/matchforceend [id]` | Fuerza el fin de una partida |
| `/matchdebug` | Muestra estado interno (matches, buckets, menús) |

El `[id]` de la partida lo ves con `/matchlist`. `[playerId]` es el ID de servidor del jugador.

---

## 9. Steam

- El **nombre** mostrado es el nombre de Steam. FiveM devuelve el nick de Steam vía `GetPlayerName`; el recurso lo usa como nombre principal.
- El **identificador** Steam (`steam:110000...`) se usa como clave persistente. Si no hay Steam, se usa `license:` y, en último caso, un identificador interno.
- Fallback configurable: `Config.Identity.fallbackName = "Jugador"`.

---

## 10. Discord — bot / API

El avatar de Discord se obtiene **solo desde el servidor** usando un bot token. El token **nunca** aparece en `client.lua`, NUI, JS, HTML o el navegador.

1. Crea una aplicación/bot en https://discord.com/developers/applications.
2. Copia el **Bot Token**.
3. Configúralo como convar en `server.cfg`:

   ```cfg
   set vintage_discord_token "TU_BOT_TOKEN"
   ```

4. El bot debe **compartir servidor** con los usuarios cuyo perfil quieras consultar (así lo exige la API de Discord).

**Importante sobre el Discord ID:** FiveM no expone el Discord ID de forma nativa. El recurso lee el identificador `discord:ID`. Necesitas un sistema de vinculación (whitelist/login con Discord) que añada `discord:ID` a los identificadores del jugador (por ejemplo DiscordRoles, Badger_Discord_API o cualquier script de rol de Discord). Sin ese identificador, el recurso usará el avatar de respaldo y seguirá funcionando.

### 11. Configuración segura de tokens

- El bot token se lee con `GetConvar('vintage_discord_token', '')` **solo en servidor**.
- El webhook de logs se lee con `GetConvar('vintage_webhook', '')`.
- **No** pongas estos valores en `config.lua` (es un archivo compartido y llegaría al cliente).

---

## 12. Avatar

- Se muestra junto a cada jugador en lista de partidas, lobby, equipos, ranking y pantalla final.
- URL: `https://cdn.discordapp.com/avatars/{discordId}/{hash}.png?size=128`.
- Si no hay Discord o no hay avatar: se usa `Config.Identity.fallbackAvatar` y, si está vacío, una inicial con color automático.

### 13. Caché

```
Jugador entra → Discord ID → ¿avatar en caché? → sí: usar → no: consultar API → guardar → NUI
```

- Caché en memoria + caché persistente en MySQL.
- TTL configurable: `Config.Discord.cacheTime` (segundos, 24h por defecto).
- No se consulta Discord continuamente. Si Discord no responde, se usa el fallback y se reintenta más tarde sin romper la interfaz.

### 14. Fallbacks

- Sin Steam → `Config.Identity.fallbackName`.
- Sin Discord → avatar de respaldo / inicial.
- Discord caído → se mantiene el último avatar en caché o el fallback.

---

## 15. Armas

En `config.lua`:

```lua
Config.Weapons = {
    ["carabina"] = { label = "Carbine Rifle", weapon = "WEAPON_CARBINERIFLE", ammo = 240 },
    ["pistola"]  = { label = "Pistol", weapon = "WEAPON_PISTOL", ammo = 200 },
}
```

Para añadir una: copia un bloque y cambia clave, `label`, `weapon` y `ammo`.

---

## 16. Mapas

Cada mapa en `Config.Maps` define los spawns de cada equipo, la zona de espera, el spawn final y los límites.

```lua
Config.Maps = {
    ["mi_mapa"] = {
        label = "Mi Mapa",
        teams = {
            A = {
                vector4(x, y, z, heading), -- spawn 1
                vector4(x, y, z, heading), -- spawn 2
                vector4(x, y, z, heading), -- spawn 3
                vector4(x, y, z, heading), -- spawn 4
            },
            B = {
                vector4(x, y, z, heading),
                vector4(x, y, z, heading),
                vector4(x, y, z, heading),
                vector4(x, y, z, heading),
            },
        },
        lobby    = vector4(x, y, z, heading),  -- zona de espera
        endSpawn = vector4(x, y, z, heading),  -- spawn al terminar
        bounds = {
            min = vector3(x, y, z),
            max = vector3(x, y, z),
        },
    },
}
```

## 17. Coordenadas

- **1V1** usa 1 spawn por equipo; **2V2** 2; **3V3** 3; **4V4** 4. Se cogen en orden (`A[1]`, `A[2]`…).
- Formato de cada posición: `vector4(x, y, z, heading)`.
- Las coordenadas **no** están hardcodeadas en la lógica; todo se lee de `config.lua`.

## 18. Spawn A

`teams.A = { ... }` — posiciones del equipo A. La primera es la del primer jugador, y así sucesivamente.

## 19. Spawn B

`teams.B = { ... }` — posiciones del equipo B.

## 20. Spawn final

`endSpawn` — donde se teleporta a todos los jugadores cuando la partida termina normalmente.

## 21. Spawn normal

`Config.DefaultSpawn` — spawn por defecto del servidor (usado por `/leave` y estados fuera de partida).

## 22. Routing buckets

- Fuera del matchmaking: bucket `0` (`Config.DefaultBucket`).
- Cada partida recibe un bucket único empezando en `Config.BucketStart = 1001`.
- Jugadores de partidas distintas **no se ven, ni se oyen, ni se disparan, ni interfieren**.
- Nunca se reutiliza un bucket que siga ocupado.
- Al terminar/salir: bucket `0`, limpieza del bucket y del estado.

---

## 23. Modos

```lua
Config.Modes = {
    ["1v1"] = { label = "1V1", maxPlayers = 2 },
    ["2v2"] = { label = "2V2", maxPlayers = 4 },
    ["3v3"] = { label = "3V3", maxPlayers = 6 },
    ["4v4"] = { label = "4V4", maxPlayers = 8 },
}
```

`maxPlayers` debe ser par (la mitad por equipo).

---

## 24. Elección de equipos

- En el lobby cada jugador puede pulsar **UNIRME A TEAM A** o **UNIRME A TEAM B**.
- El cambio se valida en servidor y actualiza la UI al instante.
- Cambiar de equipo **reinicia el READY** (anti-exploit).

## 25. Auto-balance

- `Config.AutoBalanceTeams = true` asigna al entrar al equipo con menos jugadores.
- El jugador puede cambiarse después si hay hueco.
- Si no elige equipo antes de empezar, se asigna automáticamente al equipo con menos jugadores (empate → orden de entrada).

## 26. READY e inicio de partida

- Cada jugador puede pulsar **LISTO** en el lobby. Se muestra quién está listo y quién no, por equipo (es opcional y no bloquea el inicio).
- El creador puede **organizar los equipos** libremente mientras la partida no haya empezado (cambiarse él y reubicar a los demás con los botones `UNIRME A TEAM A/B`).
- **Formato obligatorio**: no se puede iniciar hasta que cada equipo tiene exactamente la mitad del máximo (2v2 = 2 en cada equipo, 3v3 = 3 en cada equipo, 4v4 = 4...). Si no se cumple, el servidor rechaza el inicio con un aviso.
- La partida **nunca** empieza sola. La inicia **únicamente el creador** pulsando **INICIAR MATCH** (botón disponible en el lobby embebido de CREAR MATCH, en el lobby completo y junto a su partida en JUGAR).
- Hasta que los equipos no están completos, el botón muestra `ESPERANDO X/Y` deshabilitado.
- Al pulsar **INICIAR MATCH**: los equipos quedan **bloqueados** (ya nadie puede cambiar de equipo), el menú se cierra solo, se libera el foco NUI y arranca el countdown `3 · 2 · 1 · ¡YA!` de la primera ronda.
- Durante el `3/2/1` los jugadores están congelados e invulnerables; en **¡YA!** se descongelan y empieza el combate.

---

## 27. Rondas

- Best of 3 → gana el primero en llegar a 2. Best of 5 → 3. Best of 7 → 4. Best of 9 → 5. Best of 11 → 6.
- Rondas disponibles: `Config.Rounds = { 3, 5, 7, 9, 11 }`.

## 28. Countdown

- Al preparar la ronda: teleport a spawns, se da el arma configurada, se congelan los jugadores y se activa invulnerabilidad (anti spawn-kill).
- Muestra **3 · 2 · 1 · ¡YA!**.
- Durante el 3/2/1: sin movimiento, sin disparos, sin muertes.
- En **¡YA!**: descongela, quita invulnerabilidad, permite PvP y arranca el contador.

## 29. Spectate

- Al morir: pasas a espectador (cámara que sigue a tus compañeros vivos).
- Flechas **← / →** para cambiar de objetivo.
- No puedes disparar, atacar, interferir ni volver al combate hasta la siguiente ronda.
- En la siguiente ronda sales de spectate, revives, te teleportan y te dan el arma de nuevo.

## 30. Timeout / empates

`Config.RoundTimeoutMode`:

| Valor | Comportamiento |
|---|---|
| `alive_count` | Gana el equipo con más vivos al acabar el tiempo |
| `sudden_death` | Se ignora el tiempo; gana la siguiente baja |
| `draw` | La ronda no otorga punto |

`Config.MaxMatchTime = 300` (segundos por ronda; `0` = sin límite).

## 31. Vehículos

- `Config.AllowVehicles = false` prohíbe vehículos dentro del matchmaking (no entrar, no crear, no escapar del mapa).

## 32. Bounds (límites de mapa)

- `Config.Bounds.enabled` activa el control.
- `Config.Bounds.mode`:
  - `warn` → aviso en pantalla.
  - `return` → devuelve al jugador a su spawn.
  - `eliminate` → mata al jugador.
- `Config.Bounds.warnInterval` → ms entre avisos.
- La comprobación es ligera (solo durante la ronda activa).

---

## 33. Ranking

- Pestañas: `GENERAL`, `1V1`, `2V2`, `3V3`, `4V4`.
- Muestra: posición, avatar Discord, nombre Steam, victorias, ratio V/D (K/D) y XP.
- Orden: XP descendente, luego victorias, luego kills.
- Selector de temporada (histórico total o una temporada concreta).

## 34. Temporadas

- `Config.Season` define la temporada inicial.
- El ranking puede filtrarse por temporada sin perder el histórico.
- Para empezar una nueva temporada:

  ```sql
  UPDATE vintage_seasons SET active = 0;
  INSERT INTO vintage_seasons (name, start_date, end_date, active) VALUES ('Temporada 2', NOW(), NULL, 1);
  ```

  La temporada se gestiona en BD (no con comandos del recurso).

## 35. Logs

- `Config.Logging.enabled` activa los logs en consola.
- Eventos registrados: creación, entrada, salida, abandono, victoria/derrota, desconexión, administración y errores.
- Webhook opcional de Discord (solo servidor, vía convar):

  ```cfg
  set vintage_webhook "https://discord.com/api/webhooks/ID/TOKEN"
  ```

---

## 36. Revancha

- Al terminar: **JUGAR DE NUEVO** / **SALIR**.
- Si todos aceptan, se crea una partida con la misma configuración (mapa, modo, arma, rondas), **nuevo bucket** y elección de equipos de nuevo.
- Si alguien elige SALIR, se va y el resto puede continuar votando.

---

## 37. Administración (permisos)

```lua
Config.Admin = {
    acePermission = "vintage.admin",
    identifiers = {}, -- lista opcional de identificadores permitidos
    commands = { list = "matchlist", cancel = "matchcancel", kick = "matchkick", forceend = "matchforceend", debug = "matchdebug" },
}
```

Concede el permiso ACE:

```cfg
add_ace group.admin vintage.admin allow
```

(o usa `Config.Admin.identifiers = { "steam:110000..." }`).

---

## 38. Solución de problemas

| Problema | Solución |
|---|---|
| `oxmysql no disponible` | Instala/arranca `oxmysql` antes de `vintage_matches` y comprueba la cadena de conexión. |
| El menú no abre | Comprueba `/matches` y que el recurso haya arrancado sin errores de Lua. |
| Los avatares no cargan | Configura `vintage_discord_token`, comprueba que haya identificador `discord:` y que el bot comparta servidor. |
| "No estás en ninguna partida" con `/leave` | Es normal: significa que no estabas en ninguna partida. |
| Los jugadores de partidas distintas se ven | Verifica que usan buckets distintos (`/matchdebug`) y que nadie fuerza el bucket con otro recurso. |
| Me quedo congelado/muerto tras salir | El recurso restaura en `/leave` y al terminar. Si el **cliente** crasheó a mitad de partida, reconecta (la limpieza de arranque desatasca al jugador). |
| Error de contraseña | Mínimo 3 caracteres (`Config.MinPasswordLength`). |
| Las coordenadas de ejemplo son raras | Son **orientativas**; ajústalas a tu servidor antes de usarlas. |

---

## 38.1 Verificación y tests

Herramientas recomendadas antes de desplegar (no requieren lanzar el servidor):

- **Lint de Lua** ([luacheck](https://github.com/lunarmodules/luacheck)):

  ```bash
  luacheck client server config.lua fxmanifest.lua
  ```

  El recurso incluye `.luacheckrc` con los globals de FiveM/oxmysql para evitar falsos positivos.

- **Sintaxis de la NUI**:

  ```bash
  node --check web/js/app.js
  ```

- **Esquema SQL**: importa `sql/vintage_matches.sql` en una base de datos de pruebas (o deja que el recurso cree las tablas) y revisa `vintage_players` / `vintage_player_stats`.

Lista de comprobación manual en un servidor de pruebas:

1. `/matches` abre y `ESC` cierra el menú.
2. Crear una partida pública 1V1, unirse desde otra cuenta, elegir equipos y pulsar READY.
3. Verificar countdown `3/2/1/¡YA!`, marcador, muerte, spectate y fin de partida.
4. `/leave` desde lobby, ronda y spectate; confirmar restauración de posición/armas.
5. Probar partida privada con contraseña, `/matchlist`, `/matchcancel` y `/matchforceend`.
6. Abrir 2 partidas a la vez y comprobar que los jugadores no se ven entre buckets.
7. `/matchdebug` para ver buckets y estado interno.

## 39. Seguridad (resumen)

- Toda la lógica se valida en servidor: partidas, equipos, modo, mapa, arma, contraseña, READY, rondas, victorias, estadísticas, XP, abandonos y finalización.
- No se confía en la NUI para decisiones importantes.
- Un jugador no puede estar en dos partidas, crear varias, manipular equipos/rondas/XP/kills desde el cliente, ni volver a entrar en mitad de una ronda para evitar una muerte.
- Los IDs de Discord y Steam **nunca** se envían a la NUI.

---

## 40. Aviso legal / uso

- Las coordenadas de los mapas de ejemplo deben verificarse en tu servidor.
- El bot token de Discord es tu responsabilidad: no lo compartas ni lo incluyas en repositorios públicos.

---

**VintagePVP Matchmaking** — `1V1 · 2V2 · 3V3 · 4V4`.
