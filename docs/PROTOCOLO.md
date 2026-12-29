# Protocolo de comunicación

Prefijo registrado: `Soulbound` (9 bytes ≤ 16).
Longitud máxima: **255 bytes** (`C_ChatInfo.SendAddonMessage*`). Versión: `1`.

## Formato

```text
<version>|<type>|<sender>|<payload>
```

- `version`: entero `1`; otras versiones se descartan.
- `type`: `HELLO`, `PROFILE`, `LIKE`, `PASS`, `MATCH`.
- `sender`: `UnitName("player")` sanitizado.
- `payload`: vacío salvo en `HELLO`/`PROFILE`, que llevan un perfil serializado.

Delimitadores (`|`, `~`, `;`), NUL y caracteres de control se convierten en espacios antes de enviar y al recibir.

## Tipos de mensaje

| Tipo | Canal | Payload | Condición |
| --- | --- | --- | --- |
| `HELLO` | `CHANNEL` (General/Comercio de la zona) o `SAY` si hay soporte | Perfil serializado | Con *Compartir mi perfil* activo (por defecto) |
| `PROFILE` | `WHISPER` (respuesta a `HELLO`) | Perfil serializado | Con *Compartir mi perfil* activo, máx. 1 respuesta por remitente cada 60 s |
| `LIKE` | `WHISPER` | vacío | Hacia un perfil de la zona o tras like propio |
| `PASS` | `WHISPER` | vacío | Hacia un perfil de la zona |
| `MATCH` | `WHISPER` | vacío | Confirmación de match mutuo |

`HELLO` y `PROFILE` van por `SendAddonMessageLogged` (texto de usuario, reportable); el resto por `SendAddonMessage`. **Nunca** se usan `GUILD`, `PARTY`, `RAID`, `INSTANCE_CHAT`, `OFFICER` ni canales personalizados.

## Serialización de perfil

Diez campos separados por `~`:

```text
name~level~class~race~faction~zone~guild~lookingFor~interests~bio
```

`zone` es obligatoria para el filtro local: se obtiene de `GetZoneText()` y debe coincidir exactamente (normalizando mayúsculas/espacios) con la zona del receptor para que el perfil se muestre.

Límites de campo: 40 caracteres (`bio`: 100). Si el mensaje supera 200 bytes de payload, se recorta `bio` primero para no pasar los 255 bytes del mensaje completo.

## Frecuencia y anti-spam

- **Baliza de zona**: cada `beaconInterval` (180 s por defecto) mientras el jugador esté en la misma zona con el perfil activo (por defecto); al cambiar de zona se permite una baliza inmediata con guardia mínima de 15 s entre cambios.
- **Respuesta `PROFILE`**: ≤ 1 cada 60 s por remitente.
- **Perfiles caducan al salir de la zona**: `Comm.OnZoneChanged` elimina del mazo todo perfil de otra zona.
- **Sin escaneo de chat**: el addon no lee General, Trade ni ningún canal público.
