# Protocolo de comunicación

Prefijo registrado: `Soulbound` (9 bytes ≤ 16).
Longitud máxima: **255 bytes**. Versión: `1`.
**Único canal permitido: `WHISPER`** (privado, uno a uno). Nunca se envía ni se procesa nada en `CHANNEL`, `SAY`, `YELL`, `GUILD`, `PARTY`, `RAID`, `OFFICER` ni `INSTANCE_CHAT`.

## Formato

```text
<version>|<type>|<sender>|<payload>
```

- `version`: entero `1`; otras versiones se descartan.
- `type`: `PROFILE`, `LIKE`, `PASS`, `MATCH` (y `HELLO` por compatibilidad de lectura; nunca se emite).
- `sender`: `UnitName("player")` sanitizado.
- `payload`: vacío salvo en `PROFILE`, que lleva un perfil serializado.

Delimitadores (`|`, `~`, `;`), NUL y caracteres de control se convierten en espacios antes de enviar y al recibir.

## Tipos de mensaje

| Tipo | Payload | Cuándo se envía |
| --- | --- | --- |
| `PROFILE` | Perfil serializado | Solo al pulsar *Compartir con esta persona* o *Me gusta*, o como respuesta privada (máx. 1 cada 60 s por persona) |
| `LIKE` | vacío | Al pulsar *Me gusta* o *Devolver like*; va precedido de `PROFILE` si el perfil está activo |
| `PASS` | vacío | Al pulsar *Pasar* |
| `MATCH` | vacío | Confirmación de match mutuo (se envía al completarse el like recíproco; el receptor abre el susurro privado) |

`PROFILE` va por `SendAddonMessageLogged` (texto de usuario, reportable); el resto por `SendAddonMessage`.

## Serialización de perfil

Diez campos separados por `~`:

```text
name~level~class~race~faction~zone~guild~lookingFor~interests~bio
```

`zone` se obtiene de `GetZoneText()`. El receptor descarta cualquier perfil cuya zona no coincida con la suya (normalizando mayúsculas y espacios).

Límites: 40 caracteres por campo (`bio`: 100). Si el payload supera 200 bytes, se recorta `bio` primero para no pasar los 255 bytes del mensaje completo.

## Reglas de contacto y anti-spam

- **Cero emisiones automáticas**: no existen balizas, heartbeats ni `PING`.
- **Solo contactos conocidos**: se ignoran `PROFILE`/`LIKE`/`MATCH` de jugadores que no estén en la lista de cercanía (nombreplacas/objetivo/ratón), no tengan un perfil en esta zona, no nos hayan dado like o a quienes no hayamos dado like antes.
- **Likes acumulables**: un `LIKE` entrante se guarda en `db.state.incomingLikes` (nombre + fecha) hasta que el jugador lo devuelva o lo pase; los likes duplicados no generan avisos repetidos. Al devolverlo, `Matches.Decide` detecta el like previo, emite `MATCH` y la UI abre `/w <jugador>` automáticamente.
- **Respuesta limitada**: como máximo un `PROFILE` de respuesta cada 60 segundos por remitente, y solo si *Compartir mi perfil* está activo (por defecto).
- **Caducidad de cercanía**: un jugador deja de contar como «cerca» 15 segundos después de dejar de verse; al cambiar de zona se limpian la lista y los perfiles de la zona anterior.
