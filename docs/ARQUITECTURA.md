# Arquitectura

## Principio: cercanía visual, cero anuncios

Soulbound **no envía ningún mensaje a canales** (ni `CHANNEL`, ni `SAY`/`YELL`, ni `GUILD`, ni `PARTY`, ni `RAID`), **no hace `PING`**, **no emite balizas** y **no lee el chat público**. El único tráfico de red son **susurros privados `WHISPER` uno a uno**, provocados por una acción explícita del jugador.

1. **Detección pasiva** (`Comm.ScanNearby`, cada 1 s + eventos de objetivo/ratón): recoge los nombres de las nombreplacas visibles (`C_NamePlate.GetNamePlates()`), `target` y `mouseover`. No envía nada.
2. **Filtro duro de zona** (`Zone.lua`): todo perfil recibido por susurro se descarta si `profile.zone` no coincide con `GetZoneText()`. Al cambiar de zona se limpian perfiles y lista de cercanía.
3. **Contacto explícito 1:1**: *Compartir con esta persona* o *Me gusta* envía **un único `PROFILE`** (y `LIKE` si aplica) por `WHISPER` a esa persona concreta. El receptor, si tiene el perfil activo (por defecto), responde con un `PROFILE` privado (máx. 1 cada 60 s por remitente) para que ambos tengan tarjeta.
4. **Likes acumulables** (`Matches.lua`): los `LIKE` recibidos se guardan en `db.state.incomingLikes` (nombre + marca de tiempo, persistidos en `SoulboundDB`) y se muestran en la pestaña *Me gustas (N)* hasta que el jugador pulse *Devolver like* o *Pasar*. Los likes repetidos no duplican avisos.
5. **Anti-solicitación**: se ignoran `PROFILE`/`LIKE`/`MATCH` de remitentes que no estén en la lista de cercanía, no tengan un perfil conocido en esta zona, no nos hayan dado like o a quienes no hayamos dado like antes.
6. **Match y chat privado**: al devolver un like (desde *Me gustas*, *Cerca* o `/sb like`), `Matches.Decide` detecta el like previo, `Comm` envía `MATCH` y la callback `OnMatch` de `Core.lua` llama a `UI.OpenWhisper(name)` para abrir `/w <jugador>` automáticamente. Un `MATCH` entrante completa el match de forma idempotente aunque el otro jugador ya no esté a la vista.

## Módulos

| Módulo | Responsabilidad | Usa API de WoW |
| --- | --- | --- |
| `Locale.lua` | Textos `esES` / `enUS` con `ns.L(key)` | `GetLocale` |
| `Protocol.lua` | Formato de mensajes, sanitización, serialización de perfiles | No |
| `Matches.lua` | Decisiones, likes entrantes, detección de match | No |
| `Zone.lua` | Normalización y filtro estricto por zona | No |
| `Profile.lua` | Lectura de datos públicos del personaje (incluida `GetZoneText`) | `Unit*`, `GetZoneText`, `GetGuildInfo` |
| `Comm.lua` | Escaneo pasivo de cercanía, susurros privados, bloqueos, filtro de contactos | `C_ChatInfo`, `CHAT_MSG_ADDON`, `C_NamePlate`, `issecretvalue`, `Ambiguate` |
| `UI.lua` | Ventana, pestañas (Cerca / Me gustas / Matches / Mi perfil) y apertura de susurro | `CreateFrame`, `CreateTexture`, `CreateFontString`, `ChatFrame_OpenChat` |
| `Core.lua` | `SoulboundDB`, migración, eventos de zona, slash commands | Eventos, `SlashCmdList` |

Cada archivo recibe `(ADDON_NAME, ns)`. El estado persistente vive en `SoulboundDB`; la lógica de protocolo, matches y zona es Lua puro y se prueba fuera del juego con `lua5.1`.

## Limitaciones reales de WoW Forever 1.60.1

- **Interfaz `16001`**, API mainline (12.1.x): no existen `SendAddonMessage`, `RegisterAddonMessagePrefix`, `IsAddOnLoaded`, `GetSpellInfo`, etc.
- **No se puede enumerar a todos los jugadores de una zona**: la única fuente pasiva de nombres cercanos son las nombreplacas visibles, el objetivo y el ratón. Si el jugador tiene desactivadas *Nombreplacas de jugadores amistosos*, la lista «Cerca de ti» puede estar vacía; la UI lo indica.
- **No se puede leer el chat público** (`CHAT_MSG_CHANNEL` bloqueado para addons en Forever), así que General/Comercio no se escanean.
- **Dos copias del addon solo pueden intercambiar datos** mediante `C_ChatInfo.SendAddonMessage*` sobre `WHISPER` (o canales/grupos, descartados por decisión de diseño).
- **Secretos**: `CHAT_MSG_ADDON` y `UnitName` pueden devolver valores secretos en encuentros/PvP; se comprueba `issecretvalue` antes de usarlos.
- **Límites**: prefijo ≤ 16 bytes (`Soulbound`), mensaje ≤ 255 bytes sin NUL, ~10 mensajes/segundo por prefijo. Perfiles de contenido de usuario van por `SendAddonMessageLogged` (reportables).
- **Cuentas de prueba/veterano** no pueden enviar mensajes de addon.

## Seguridad de datos entrantes

- Solo se procesa el prefijo `Soulbound` y únicamente el canal `WHISPER`.
- Se ignoran mensajes propios, de jugadores bloqueados, de no contactos y de otras zonas.
- `Protocol.Decode` y `Protocol.DeserializeProfile` validan versión, tipos, delimitadores y longitud; nunca se usa `loadstring`.
- Los nombres se normalizan (`Ambiguate` + quitar `-Realm` + minúsculas) antes de usarlos como claves.
