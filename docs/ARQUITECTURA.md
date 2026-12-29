# Arquitectura

## Principio: cercanía local, sin spam

Soulbound **no** envía `PING` masivos, **no** difunde nada a hermandad/grupo/raid y **no** escanea el chat público. El descubrimiento es estrictamente local a la zona del jugador:

1. **Perfil activo por defecto (opt-out)**: se anuncia automáticamente solo dentro de la zona local; el jugador puede desactivarlo en *Mi perfil*. Bio, intereses y "busco" empiezan vacíos.
2. **Baliza de zona** (`Comm.SendLocalHello`): un único `HELLO` silencioso por zona, dirigido a los canales locales integrados (IDs 1/2: General/Comercio de la zona actual) mediante `C_ChatInfo.SendAddonMessageLogged(..., "CHANNEL", id)`. Si el cliente no permite `CHANNEL`, prueba una sola vez por `SAY` (alcance ~10 yardas) y, si tampoco, desactiva la baliza y lo indica en `/sb estado`.
3. **Filtro duro de zona** (`Zone.lua`): todo `HELLO`/`PROFILE` recibido se descarta si `profile.zone` no coincide exactamente con `GetZoneText()`. Al cambiar de zona se borran los perfiles de la zona anterior.
4. **Cercanía pasiva** (`Comm.NearbyPlayers`): los nombres de las nombreplacas visibles se muestran como "Cerca: N" y dan prioridad en el mazo, sin enviar ningún paquete.
5. **Interacción uno a uno**: *Me gusta* / *Pasar* son susurros privados (`WHISPER`) a una sola persona. Un `LIKE` entrante se ignora si no viene de un perfil de la zona o de alguien a quien ya dimos like.

## Módulos

| Módulo | Responsabilidad | Usa API de WoW |
| --- | --- | --- |
| `Locale.lua` | Textos `esES` / `enUS` con `ns.L(key)` | `GetLocale` |
| `Protocol.lua` | Formato de mensajes, sanitización, serialización de perfiles | No |
| `Matches.lua` | Decisiones, likes entrantes, detección de match | No |
| `Zone.lua` | Normalización y filtro estricto por zona, cadencia de baliza | No |
| `Profile.lua` | Lectura de datos públicos del personaje (incluida `GetZoneText`) | `Unit*`, `GetZoneText`, `GetGuildInfo` |
| `Comm.lua` | Prefijo, baliza local, recibos, bloqueos, nombreplacas | `C_ChatInfo`, `CHAT_MSG_ADDON`, `GetChannelName`, `C_NamePlate`, `issecretvalue`, `Ambiguate` |
| `UI.lua` | Ventana, pestañas (Descubrir / Matches / Mi perfil) | `CreateFrame`, `CreateTexture`, `CreateFontString` |
| `Core.lua` | `SoulboundDB`, migración, eventos de zona, slash commands | Eventos, `SlashCmdList`, `C_Timer` |

Cada archivo recibe `(ADDON_NAME, ns)`. El estado persistente vive en `SoulboundDB`; la lógica de protocolo, matches y zona es Lua puro y se prueba fuera del juego con `lua5.1`.

## Limitaciones reales de WoW Forever 1.60.1

- **Interfaz `16001`**, API mainline (12.1.x): no existen `SendAddonMessage`, `RegisterAddonMessagePrefix`, `IsAddOnLoaded`, `GetSpellInfo`, etc.
- **Canales**: los addons **no pueden leer** `CHAT_MSG_CHANNEL` en Forever (General/Trade no son escaneables). El envío por `CHANNEL` estuvo bloqueado al lanzamiento (`InvalidChannel 7`, `AreOutgoingAddonChatMessagesRestricted() == true`) y se re-habilitó en actualizaciones posteriores para canales personalizados; el soporte en la build del jugador se detecta **en tiempo de ejecución** y se reporta en `/sb estado`.
- **`/say` de addon**: en cliente mainline suele devolver `InvalidChatType (4)`; si en Forever está permitido, ofrece proximidad real de ~10 yardas como respaldo.
- **Secretos**: `CHAT_MSG_ADDON` puede entregar `text` como valor secreto durante encuentros/PvP. Se comprueba `issecretvalue` antes de usarlo; lo mismo para `UnitName` de nombreplacas.
- **Límites**: prefijo ≤ 16 bytes (`Soulbound`), mensaje ≤ 255 bytes sin NUL, ~10 mensajes/segundo por prefijo. La baliza se reemite como mucho cada 180 s en la misma zona (y con guardia anti-salto de 15 s al cambiar de zona).
- **Perfiles con contenido de usuario** se envían con `SendAddonMessageLogged` (reportables). El resto con `SendAddonMessage`.
- **Cuentas de prueba/veterano** no pueden enviar mensajes de addon.

## Seguridad de datos entrantes

- Solo se procesa el prefijo `Soulbound`; se ignoran mensajes propios, bloqueados, de `GUILD`/`PARTY`/`RAID`/`INSTANCE_CHAT`/`OFFICER`, y cualquier perfil cuya zona no coincida con la actual.
- `Protocol.Decode` y `Protocol.DeserializeProfile` validan versión, tipos, delimitadores y longitud; nunca se usa `loadstring`.
- Los nombres se normalizan (`Ambiguate` + quitar `-Realm` + minúsculas) antes de usarlos como claves.
