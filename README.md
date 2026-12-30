# Soulbound 💗

Addon de **WoW Forever 1.60.1** (Interface `16001`) para conocer gente **que tienes cerca** con mecánica tipo *Tinder*: estás en Forjaz y ves a la gente de tu zona con la que te cruzas; das **Me gusta** o **Pasas**, y si ambos se gustan se genera un **match** con susurro directo.

> **Cero anuncios:** el addon **no envía nada** a General, Comercio, `/say`, hermandad ni grupo, y tampoco lee el chat público. Detecta pasivamente quién tienes cerca (nombreplacas, objetivo y ratón) y solo habla **en privado, uno a uno, cuando tú pulsas un botón**.

## Qué incluye (v0.9.24)

- **Descubrimiento por cercanía visual, sin mensajes automáticos**:
  - Escanea cada segundo las nombreplacas visibles, tu objetivo y el ratón para construir la lista «Cerca de ti». No emite ningún paquete mientras observas.
  - **Filtro estricto por zona** (`Zone.lua`): los perfiles de otras zonas se descartan y se limpian al cambiar de zona.
  - Si aún no has intercambiado datos con alguien cercano, su tarjeta muestra solo el nombre y el botón **«Compartir con esta persona»**.
- **Perfil activo por defecto (opt-out)**: al pulsar *Compartir con esta persona* o *Me gusta* se envía **un único susurro privado** con tu perfil; la otra persona responde en privado si quiere (o si tiene el perfil activo). Puedes desactivarlo en *Mi perfil*.
- **Likes acumulables tipo Tinder**: la pestaña **Me gustas (N)** guarda todos los likes recibidos (con contador en la pestaña y aviso en la tarjeta) hasta que decidas **Devolver like** o **Pasar**. Puedes devolver el like desde *Me gustas* o desde *Cerca*; en ambos casos se genera el match y **se abre automáticamente la ventana de susurro privado**.
- **Tarjetas y matches**: *Me gusta / Pasar / Bloquear*, lista de matches con *Susurrar* y detección de like mutuo por susurros privados.
- **Pruebas unitarias** en Lua puro (`Protocol`, `Matches`, `Zone`), empaquetado y CI con Release automático.

## Instalación en WoW Forever

1. Descarga `Soulbound-0.9.24.zip` desde [Releases](../../releases) (o genera tu zip con `./scripts/package.sh`).
2. Extrae la carpeta `Soulbound` (la que contiene `Soulbound.toc`) en:

   ```
   World of Warcraft/_forever_/Interface/AddOns/Soulbound/
   ```

3. Activa Soulbound en **AddOns** en la pantalla de personaje y entra al juego.
4. Abre `/sb`. Si no aparece nadie en «Cerca de ti», activa **Nombreplacas de jugadores amistosos** en *Interfaz → Combate*.

> WoW Forever usa `_forever_`, **no** `_retail_` ni `_classic_`. El addon declara `## Interface: 16001` y `## AllowLoadGameType: forever`.

## Cómo se conocen dos jugadores

1. Ambos tienen Soulbound instalado y están físicamente cerca en la misma zona.
2. Uno ve al otro en «Cerca de ti» y pulsa **«Compartir con esta persona»** o **«Me gusta»** → se envía **un solo susurro privado** (`WHISPER`) con su perfil (y el like, si aplica).
3. El receptor acumula el like en **Me gustas (N)** y, con el perfil activo, responde en privado con el suyo (máx. 1 vez por minuto por persona).
4. Al **devolver el like** (desde *Me gustas* o desde *Cerca*) se genera el match, aparece en **Matches** y **se abre la ventana de susurro privado** automáticamente. Los likes pendientes se guardan en `SoulboundDB` entre sesiones.

## Comandos

| Comando | Acción |
| --- | --- |
| `/sb`, `/soulbound` | Abre/cierra la ventana |
| `/sb estado` | Muestra zona, perfil, gente cerca, likes recibidos, perfiles recibidos y matches |
| `/sb likes` | Abre la pestaña con los likes recibidos pendientes |
| `/sb perfil` | Abre la pestaña de perfil y el interruptor de privacidad |
| `/sb matches` | Abre la lista de matches |
| `/sb like <jugador>` | Envía un like privado (y tu perfil) por susurro |
| `/sb pasar <jugador>` | Envía un pase privado |
| `/sb limpiar` | Borra el historial local de decisiones y matches |
| `/sb dummy` | Crea perfiles ficticios locales para probar la UI (no envía nada) |
| `/sb debug` | Activa mensajes de depuración |
| `/sb ayuda` | Lista de comandos |

## Privacidad y límites

- **Ningún mensaje automático a canales ni a desconocidos**: la única salida de red son susurros privados iniciados por ti o respuestas uno a uno a alguien con quien ya tuviste contacto.
- Se ignoran perfiles y likes de jugadores que no estén cerca ni hayan interactuado contigo, y cualquier perfil de otra zona.
- Comunicación vía `C_ChatInfo.SendAddonMessage*` (≤ 255 bytes, ~10 mensajes/s por prefijo). Las cuentas de prueba/veterano de Forever no pueden enviar mensajes de addon.
- **Sin servidor ni HTTP**: todo se guarda en `SoulboundDB` (SavedVariables locales).

## Estructura

```
Soulbound/
├── Soulbound.toc     # Manifiesto para Forever (16001)
├── Locale.lua        # Textos esES / enUS
├── Protocol.lua      # Codificación y serialización (Lua puro)
├── Matches.lua       # Máquina de estados de likes y matches (Lua puro)
├── Zone.lua          # Normalización y filtro por zona (Lua puro)
├── Profile.lua       # Datos del personaje + GetZoneText
├── Comm.lua          # Escaneo pasivo de cercanía y susurros privados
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
