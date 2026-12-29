# Protocolo de comunicación

Prefijo registrado: `Soulbound` (9 bytes ≤ 16).
Longitud máxima de cada mensaje: **255 bytes** (`C_ChatInfo.SendAddonMessage*`). Versión actual: `1`.

## Formato

```text
<version>|<type>|<sender>|<payload>
```

- `version`: entero, actualmente `1`. Los mensajes de otras versiones se descartan.
- `type`: uno de `HELLO`, `PROFILE`, `PING`, `ACK`, `LIKE`, `PASS`, `MATCH`.
- `sender`: nombre del remitente (`UnitName("player")`), sin `|`, `~`, `;` ni caracteres de control.
- `payload`: depende del tipo; vacío para `LIKE`, `PASS` y `MATCH`.

Los caracteres `|`, `~`, `;`, NUL y el resto de caracteres de control se reemplazan por espacios antes de enviar o al recibir. Los espacios repetidos se colapsan.

## Tipos de mensaje

| Tipo | Canal habitual | Payload | Significado |
| --- | --- | --- | --- |
| `HELLO` | `GUILD`, `PARTY`, `RAID` / `INSTANCE_CHAT` | Perfil serializado | "Estoy aquí y comparto este perfil" |
| `PROFILE` | `WHISPER` (respuesta a `HELLO` o `PING`) | Perfil serializado | Entrega directa del perfil (solo si hay opt-in) |
| `PING` | `WHISPER` | vacío | ¿Tienes Soulbound instalado? |
| `ACK` | `WHISPER` (respuesta a `PING`) | `private` | Confirma presencia sin revelar datos personales |
| `LIKE` | `WHISPER` | vacío | Me ha gustado este jugador |
| `PASS` | `WHISPER` | vacío | He pasado de este jugador |
| `MATCH` | `WHISPER` | vacío | Confirmación de match mutuo |

`HELLO` y `PROFILE` se envían con `SendAddonMessageLogged` (texto de usuario, reportable). El resto con `SendAddonMessage`.

`ACK` con payload `public` se acepta al recibir por compatibilidad, pero el emisor actual nunca envía el perfil sin opt-in: responde `PROFILE` si compartió perfil o `ACK private` en caso contrario.

## Serialización de perfil

Diez campos unidos por `~`, en este orden:

```text
name~level~class~race~faction~zone~guild~lookingFor~interests~bio
```

- Campos de texto: máximo 40 caracteres (`bio`: 100).
- Si el mensaje completo supera el límite, se recorta `bio` primero.
- `level` se parsea como número al recibir (por defecto `1`).
- `name` del sobre (`sender`) prevalece como identificador; el campo `name` del perfil es solo informativo.

## Reglas de frecuencia

- `HELLO` solo si `settings.shareProfile == true`, como mínimo cada `settings.broadcastInterval` segundos (300 por defecto), y solo si hay un canal disponible.
- Respuesta `PROFILE`/`ACK` a un `HELLO` o `PING`: como máximo una cada 60 segundos por remitente.
- `PING` por descubrimiento activo: como máximo uno cada 600 segundos por destino, en tandas de 4 con 0,4 s entre tandas y un máximo de 40 destinos por invocación.
- No se reenvían ni propagan mensajes de terceros: todo es point-to-point o al canal del grupo/hermandad del propio jugador.
