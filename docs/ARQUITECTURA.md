# Arquitectura

## Objetivo

Mantener el addon **pequeño, sin dependencias externas y auditable**. La lógica pura (protocolo y matches) está separada de la API de WoW para poder probarla en Lua estándar sin cliente.

## Módulos

| Módulo | Responsabilidad | Usa API de WoW |
| --- | --- | --- |
| `Locale.lua` | Diccionarios `esES` / `enUS` con `ns.L(key)` | `GetLocale` |
| `Protocol.lua` | Formato de mensajes, sanitización, serialización de perfiles | No |
| `Matches.lua` | Decisiones, likes entrantes, detección de match | No |
| `Profile.lua` | Obtener hechos públicos del personaje y mezclar campos editables | `UnitName`, `UnitLevel`, `UnitClass`, `UnitRace`, `UnitFactionGroup`, `GetZoneText`, `GetGuildInfo` |
| `Comm.lua` | Registro de prefijo, envío/recepción, throttling, opt-in y bloqueos | `C_ChatInfo`, `CHAT_MSG_ADDON`, `issecretvalue`, `Ambiguate` |
| `UI.lua` | Ventana, pestañas (Descubrir / Matches / Perfil) | `CreateFrame`, `CreateTexture`, `CreateFontString` |
| `Core.lua` | `SoulboundDB`, migración de estado, eventos, slash commands, heartbeat | Eventos, `SlashCmdList`, `C_Timer` |

Cada archivo recibe `(ADDON_NAME, ns)` como argumentos del chunk, el patrón estándar de addons modernos. El estado en memoria vive en la tabla privada `ns`; la persistencia vive en la variable global `SoulboundDB` declarada en el `.toc`.

## Flujo de datos

```text
Jugador A                                  Jugador B
    |  PING (WHISPER, /sb buscar)             |
    |---------------------------------------->|
    |     PROFILE si B comparte, o ACK private |
    |<----------------------------------------|
    |  db.discovered[B] = { hasAddon = true } |
    |  db.candidates[B] si compartió perfil  |
    |                                         |
    |  LIKE (WHISPER)                         |
    |---------------------------------------->|
    |                         LIKE (WHISPER)  |
    |<----------------------------------------|
    |  Matches.Decide -> mutual = true        |
    |  MATCH (WHISPER) de confirmación        |
    |<----------------------------------------|
    |  ambos ven el match en su lista         |
```

Además, con `shareProfile = true`, `HELLO` se difunde periódicamente a `GUILD`, `PARTY` y `RAID` / `INSTANCE_CHAT`.

Tanto `Matches.Decide` (like local) como `Matches.ReceiveLike` (like remoto) pueden disparar el match; el mensaje `MATCH` evita desincronizaciones cuando un like llega antes de que el otro jugador haya pulsado el botón.

## Limitaciones de la API de WoW Forever 1.60.1

- **Interfaz `16001`**, API moderna (*mainline* 12.1.x). No existen los globals antiguos `SendAddonMessage`, `RegisterAddonMessagePrefix`, `IsAddOnLoaded`, `GetSpellInfo`, etc.
- **Secretos / addon disarmament**: `CHAT_MSG_ADDON` puede entregar `text` como valor secreto durante encuentros o PvP. Se comprueba `issecretvalue(text)` antes de tocarlo; tampoco se pueden pasar secretos a `C_ChatInfo.SendAddonMessage`.
- **Lockdown de chat**: `C_ChatInfo.InChatMessagingLockdown()` y `C_ChatInfo.AreOutgoingAddonChatMessagesRestricted()` bloquean envíos en ciertos contextos. El addon falla silenciosamente en vez de lanzar errores.
- **Cuentas de prueba/veterano**: no pueden enviar mensajes de addon en Forever 1.60.1.
- **Límites de mensaje**: prefijo ≤ 16 bytes (`Soulbound` = 9), payload ≤ 255 bytes sin NUL, ~10 mensajes/segundo por prefijo. Los perfiles se sanitizan y recortan antes de enviarse; el *heartbeat* es cada 300 s por defecto.
- **Contenido escrito por jugadores**: se envía con `C_ChatInfo.SendAddonMessageLogged` (mensaje registrado y reportable). El resto de mensajes usan `C_ChatInfo.SendAddonMessage`.
- **Sin HTTP saliente**: un addon de WoW no puede llamar a una API web externa. Cualquier funcionamiento "global" tiene que pasar por canales del juego o por una aplicación/web complementaria que el jugador abra aparte.

## Seguridad de datos entrantes

- Se ignora cualquier mensaje cuyo prefijo no sea `Soulbound`, o cuyo remitente sea el propio jugador o esté en `db.blocked`.
- `Protocol.Decode` y `Protocol.DeserializeProfile` validan versión, tipos, delimitadores y longitud; nunca se usa `loadstring` ni se interpreta código recibido.
- Los nombres se normalizan (`Ambiguate` + quitar `-Realm` + minúsculas) antes de usarlos como claves.
