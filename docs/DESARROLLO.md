# Desarrollo

## Requisitos locales

- `lua5.1` (o `luajit`) y `luac` para pruebas y chequeo de sintaxis.
- `zip` para empaquetar el release.
- Un cliente de **WoW Forever 1.60.1** para probar en juego.

## Comandos

```bash
./scripts/test.sh        # ejecuta tests/run.lua y luac -p sobre Soulbound/*.lua
./scripts/package.sh     # genera dist/Soulbound-<version>.zip
```

El zip contiene la carpeta `Soulbound/` lista para copiar a:

```
<WoW>/_forever_/Interface/AddOns/
```

Después de cambiar archivos mientras el juego está abierto: `/reload`. Si la variable `SoulboundDB` cambia de esquema, `Core.lua` reconstruye `db.state` al entrar, así que las migraciones son sencillas.

## Escribir pruebas

`Protocol.lua`, `Matches.lua` y `Zone.lua` no llaman a la API de WoW: se cargan con `dofile` desde `tests/*.lua` y se validan con `tests/test_helper.lua`. Cualquier lógica nueva (filtros, puntuación de compatibilidad, anti-spam) debe añadirse ahí en vez de dentro de `UI.lua` o `Comm.lua` para mantenerla testeable.

## APIs confirmadas para Forever 1.60.1 (Interface 16001)

- `C_ChatInfo.RegisterAddonMessagePrefix` (no el global antiguo).
- `C_ChatInfo.SendAddonMessage` / `C_ChatInfo.SendAddonMessageLogged`.
- `C_ChatInfo.InChatMessagingLockdown`, `C_ChatInfo.AreOutgoingAddonChatMessagesRestricted`.
- `CHAT_MSG_ADDON(prefix, text, channel, sender, ...)` con posible `issecretvalue(text)`.
- `Ambiguate(sender, "none")` para normalizar `Nombre-Realm`.
- TOC: `## Interface: 16001`, `## AllowLoadGameType: forever`.

Referencias útiles:
- [Patch 1.60.1/API changes (Warcraft Wiki)](https://warcraft.wiki.gg/wiki/Patch_1.60.1/API_changes)
- [C_ChatInfo.SendAddonMessage (Warcraft Wiki)](https://warcraft.wiki.gg/wiki/API:C_ChatInfo.SendAddonMessage)
- [ForeverAPI](https://github.com/zmarotrix/ForeverAPI)

## Estilo

- Identificadores y comentarios en inglés; textos visibles en `Locale.lua`.
- Sin bibliotecas externas por ahora; si se añaden, deben incluirse dentro de la carpeta del addon.
- Ninguna llamada a `loadstring` sobre datos de otros jugadores.
