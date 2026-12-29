# Soulbound 💗

Addon de **WoW Forever 1.60.1** (Interface `16001`) para conocer gente dentro del juego con una mecánica tipo *Tinder*: descubres perfiles de otros jugadores, das **Me gusta** o **Pasas**, y cuando ambos se gustan se genera un **match** con acceso directo al susurro.

> **Estado:** base del repositorio (v0.2.0). Incluye un addon instalable con el flujo mínimo completo, protocolo de comunicación documentado, pruebas unitarias y empaquetado automático. Todavía **no** tiene servidor central ni canal global.

## Qué incluye esta base

- **Perfil opt-in**: tus datos personales (bio, intereses, qué buscas) no se comparten hasta que activas *Compartir mi perfil*.
- **Descubrimiento activo**: `/sb buscar` (o el botón *Buscar jugadores*) pregunta por susurro a tu hermandad y grupo quién tiene Soulbound; además hay difusión periódica en `GUILD`, `PARTY`, `RAID` / `INSTANCE_CHAT`.
- **Deck de perfiles**: tarjeta con nombre, nivel, raza, clase, facción, zona, hermandad, bio e intereses, con botones *Me gusta*, *Pasar* y *Bloquear*.
- **Matches mutuos**: state machine que detecta el like recíproco, guarda la lista de matches y permite susurrar con un clic.
- **Comandos** y ventana movible sin dependencias externas (sin Ace3 ni bibliotecas de terceros).
- **Pruebas unitarias** en Lua puro (`Protocol` y `Matches`) ejecutables sin abrir el juego.

## Instalación en WoW Forever

1. Descarga `Soulbound-0.2.0.zip` desde [Releases](../../releases) (o genera tu propio zip con `./scripts/package.sh`).
2. Extrae la carpeta `Soulbound` (la que contiene `Soulbound.toc`) en:

   ```
   World of Warcraft/_forever_/Interface/AddOns/Soulbound/
   ```
3. Inicia sesión, pulsa **AddOns** en la pantalla de personaje y activa Soulbound.
4. Abre el juego y escribe `/sb` o `/soulbound`.

> WoW Forever usa la carpeta `_forever_`, **no** `_retail_` ni `_classic_`. El addon declara `## Interface: 16001` y `## AllowLoadGameType: forever`.

## Comandos

| Comando | Acción |
| --- | --- |
| `/sb`, `/soulbound` | Abre/cierra la ventana |
| `/sb buscar` | Pregunta a hermandad y grupo quién tiene Soulbound |
| `/sb estado` | Muestra tu visibilidad, perfiles conocidos y matches |
| `/sb perfil` | Abre la pestaña de perfil y opciones de privacidad |
| `/sb matches` | Abre la lista de matches |
| `/sb like <jugador>` | Envía un like a un jugador (aunque no esté en tu grupo) |
| `/sb pasar <jugador>` | Envía un pase |
| `/sb limpiar` | Borra el historial local de decisiones y matches |
| `/sb debug` | Activa/desactiva mensajes de depuración |
| `/sb ayuda` | Muestra la lista de comandos |

## Privacidad y límites

- El perfil **empieza apagado**. Solo se difunde cuando lo activas explícitamente.
- La comunicación usa el canal de addons del propio juego (`C_ChatInfo.SendAddonMessage*`), con límite de **255 bytes** por mensaje y *throttling* del servidor (10 mensajes/segundo por prefijo).
- Solo funciona con jugadores que también tengan Soulbound instalado y estén conectados dentro de tu hermandad, grupo o alcance de susurro. Si nadie más lo tiene instalado, el mazo de Descubrir estará vacío: usa `/sb estado` para comprobarlo.
- Quien no haya activado *Compartir mi perfil* solo responde `ACK` ("tengo el addon"), sin enviar ningún dato personal.
- Las cuentas de prueba/veterano de Forever **no pueden enviar mensajes de addon**.
- Nunca se envía información a servidores externos; todo se guarda en `SoulboundDB` (SavedVariables locales).

## Estructura

```
Soulbound/
├── Soulbound.toc     # Manifiesto para Forever (16001)
├── Locale.lua        # Textos esES / enUS
├── Protocol.lua      # Codificación, validación y serialización (Lua puro)
├── Matches.lua       # Máquina de estados de likes y matches (Lua puro)
├── Profile.lua       # Lectura de datos del personaje
├── Comm.lua          # C_ChatInfo, envío/recepción, throttle y privacidad
├── UI.lua            # Ventana, pestañas y tarjetas
└── Core.lua          # SavedVariables, eventos y comandos
docs/                 # Arquitectura, protocolo, hoja de ruta y desarrollo
scripts/              # test.sh y package.sh
tests/                # Pruebas unitarias con lua5.1
```

## Desarrollo

```bash
./scripts/test.sh        # pruebas unitarias + luac -p
./scripts/package.sh     # genera dist/Soulbound-0.1.0.zip
```

Ver [docs/DESARROLLO.md](docs/DESARROLLO.md) para detalles sobre la API de Forever y cómo probar en cliente.

## ¿Qué sigue?

Las opciones para continuar están en [docs/HOJA_DE_RUTA.md](docs/HOJA_DE_RUTA.md).

## Contribuir

Lee [CONTRIBUTING.md](CONTRIBUTING.md). Los issues y PR son bienvenidos.

## Licencia

[MIT](LICENSE) — ver `LICENSE`.
