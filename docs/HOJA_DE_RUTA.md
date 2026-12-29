# Hoja de ruta y opciones para continuar

La base (v0.1.0) ya permite instalar el addon y probar el flujo completo dentro de hermandad/grupo. A partir de aquí hay varias direcciones posibles, ordenadas por coste y alcance.

## Opción A — Pulir el MVP 100% en juego (recomendada para empezar)

- Pruebas reales en cliente de WoW Forever 1.60.1 con 2–3 jugadores.
- Ajustar UI (iconos de corazón/cruz, animación de tarjeta, sonido de match, minimap button).
- Añadir filtros en Descubrir (nivel, facción, "busco...") y mostrar "quién tiene el addon" en el grupo.
- Traducciones completas y pulido de textos.
- **Ventaja:** sin infraestructura, sin costes, se puede publicar pronto en CurseForge/Wago.
- **Limitación:** el descubrimiento se limita a hermandad, grupo y susurros directos.

## Opción B — Descubrimiento amplio dentro del juego

- Canal/comunidad dedicada opt-in (investigar `CHANNEL` en Forever, `JoinChannel` / `C_ChatInfo`, o comunidades nativas).
- Directorio ligero mediante susurros a jugadores online de la lista de amigos/hermandad con detección de versión.
- Mejor anti-spam y control de reputación (reportes, bloqueo global local, lista de ignorados).
- **Ventaja:** sigue siendo 100% addon, sin servidor.
- **Riesgo:** límites de throttling, posibles restricciones de canal en Forever y escalabilidad limitada.

## Opción C — Backend opcional (web + API)

- Servicio externo (por ejemplo Cloudflare Workers + D1 o un VPS pequeño) con perfiles opt-in, swipes, matches mutuos y cola de mensajes.
- Web complementaria para gestionar perfil, preferencias y ver matches fuera del juego.
- El addon seguiría sin poder hacer HTTP: sincronizaría mediante códigos/colas o un companion app en el navegador.
- **Ventaja:** descubrimiento por servidor completo, como Tinder.
- **Limitación:** más trabajo, hosting, moderación, privacidad y cumplimiento de normas del juego; conviene validar primero la aceptación de la comunidad.

## Opción D — Enfoque social / eventos en vez de citas

- Rebranding hacia "finding party / amigos": tarjetas con rol, horario, idioma, contenido buscado (dungeons, raids, PvP, roleplay).
- Matches = invitación rápida a grupo o hermandad.
- **Ventaja:** encaja mejor con la mayoría de jugadores y reduce connotaciones personales; reutiliza toda la base actual.

## Siguientes pasos sugeridos

1. Elegir dirección (A o D suelen ser el primer paso más sensato).
2. Probar el addon en cliente real con un par de cuentas/amigos y recoger feedback.
3. Definir el alcance del primer release público (`v0.2.0`) y publicarlo en GitHub Releases / CurseForge / Wago.
