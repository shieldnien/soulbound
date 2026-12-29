# Soulbound 💗

Addon de **WoW Forever 1.60.1** (Interface `16001`) para conocer gente **de tu misma zona local** con mecánica tipo *Tinder*: estás en Forjaz, descubres gente en Forjaz; estás en Ventormenta, descubres gente en Ventormenta. Das **Me gusta** o **Pasas**, y cuando ambos se gustan se genera un **match** con susurro directo.

> **Diseño sin spam:** nada de `PING` masivos, nada de difusión a hermandad/grupo, nada de leer el chat público. Solo una baliza silenciosa y opt-in limitada a tu zona, y susurros privados uno a uno.

## Qué incluye esta base (v0.3.0)

- **Descubrimiento por cercanía**:
  - Baliza `HELLO` silenciosa en los canales locales integrados de tu zona (General / Comercio) y, si el cliente no lo permite, respaldo por alcance `/say` (~10 yardas). Se detecta en tiempo de ejecución y se muestra en `/sb estado`.
  - **Filtro estricto por zona**: los perfiles de otras zonas nunca entran al mazo y se limpian automáticamente al cambiar de zona.
  - **Cercanía pasiva**: los jugadores con nombreplaca visible cerca de ti se cuentan y priorizan en el mazo sin enviar ningún mensaje.
- **Perfil opt-in**: bio, intereses y "busco" no se comparten hasta que activas *Compartir mi perfil (solo en mi zona)*.
- **Tarjetas y matches**: *Me gusta / Pasar / Bloquear*, lista de matches con botón *Susurrar* y detección de like mutuo.
- **Pruebas unitarias** en Lua puro (`Protocol`, `Matches`, `Zone`) sin abrir el juego, empaquetado y CI con Release automático.

## Instalación en WoW Forever

1. Descarga `Soulbound-0.3.0.zip` desde [Releases](../../releases) (o genera tu zip con `./scripts/package.sh`).
2. Extrae la carpeta `Soulbound` (la que contiene `Soulbound.toc`) en:

   ```
   World of Warcraft/_forever_/Interface/AddOns/Soulbound/
   ```

3. Activa Soulbound en **AddOns** en la pantalla de personaje y entra al juego.
4. Abre `/sb`, ve a **Mi perfil**, activa *Compartir mi perfil (solo en mi zona)* y pulsa Guardar.

> WoW Forever usa `_forever_`, **no** `_retail_` ni `_classic_`. El addon declara `## Interface: 16001` y `## AllowLoadGameType: forever`.

## Comandos

| Comando | Acción |
| --- | --- |
| `/sb`, `/soulbound` | Abre/cierra la ventana |
| `/sb estado` | Muestra zona, visibilidad, estado de la baliza local, perfiles en zona, cerca y matches |
| `/sb perfil` | Abre la pestaña de perfil y privacidad |
| `/sb matches` | Abre la lista de matches |
| `/sb like <jugador>` | Envía un like privado por susurro |
| `/sb pasar <jugador>` | Envía un pase privado |
| `/sb limpiar` | Borra el historial local de decisiones y matches |
| `/sb debug` | Muestra el código devuelto por la baliza local |
| `/sb ayuda` | Lista de comandos |

## Privacidad y límites

- El perfil empieza **apagado**. Solo se anuncia en tu zona si lo activas.
- Se ignoran los likes que no vengan de un perfil de tu zona o de alguien a quien ya hayas dado like.
- La comunicación usa `C_ChatInfo.SendAddonMessage*` (≤ 255 bytes, ~10 mensajes/s por prefijo). Las cuentas de prueba/veterano de Forever no pueden enviar mensajes de addon.
- **Sin servidor ni HTTP**: para ver tarjetas necesitas otra persona en la misma zona que también tenga Soulbound y haya compartido su perfil. Si nadie lo tiene, `/sb estado` te lo indica claramente.
- Nada se envía a servidores externos; todo se guarda en `SoulboundDB` (SavedVariables locales).

## Estructura

```
Soulbound/
├── Soulbound.toc     # Manifiesto para Forever (16001)
├── Locale.lua        # Textos esES / enUS
├── Protocol.lua      # Codificación y serialización (Lua puro)
├── Matches.lua       # Máquina de estados de likes y matches (Lua puro)
├── Zone.lua          # Filtro local y cadencia de baliza (Lua puro)
├── Profile.lua       # Datos del personaje + GetZoneText
├── Comm.lua          # Baliza de zona, recibos, nombreplacas, privacidad
├── UI.lua            # Ventana, pestañas y tarjetas
└── Core.lua          # SavedVariables, eventos y comandos
docs/                 # Arquitectura, protocolo, hoja de ruta y desarrollo
scripts/              # test.sh y package.sh
tests/                # Pruebas unitarias con lua5.1
```

## Desarrollo

```bash
./scripts/test.sh        # pruebas unitarias + luac -p
./scripts/package.sh     # genera dist/Soulbound-<version>.zip
```

Ver [docs/DESARROLLO.md](docs/DESARROLLO.md) para la API de Forever y pruebas en cliente.

## ¿Qué sigue?

Opciones de evolución en [docs/HOJA_DE_RUTA.md](docs/HOJA_DE_RUTA.md).

## Contribuir y licencia

[CONTRIBUTING.md](CONTRIBUTING.md) · Licencia [MIT](LICENSE).
