# Hoja de ruta

La v0.3.0 ya implementa el modelo elegido: **descubrimiento por zona local, sin spam ni búsquedas masivas**. Las siguientes decisiones dependen de lo que permita realmente la build de Forever del jugador (comprobar con `/sb estado` y `/sb debug`).

## Paso 0 — Verificar la baliza en cliente real

- Si `/sb estado` dice **Baliza local: canal local**, Forever permite `CHANNEL`: el descubrimiento por zona ya funciona tal cual.
- Si dice **alcance /say**, solo se descubren jugadores a ~10 yardas (ideal para una capital concurrida, pero no toda Forjaz).
- Si dice **restringida / desactivada**, el cliente bloquea los canales locales: hay que decidir el siguiente mecanismo sin romper la regla de "sin spam".

## Opción A — Confirmar y pulir la experiencia local (recomendada)

- Mejorar la tarjeta con información de zona, iconos, animación y sonido de match.
- Ajustar la cadencia y el radio según feedback real en Forjaz y Ventormenta.
- Añadir botón en el minimapa y filtros ("busco grupo", "roleplay", nivel).
- Publicar `v0.4.0` en CurseForge / Wago.

## Opción B — Si `CHANNEL` está bloqueado: descubrimiento por contacto visual

- Usar nombreplacas visibles (`C_NamePlate.GetNamePlates()`) para construir la lista de jugadores cercanos y permitir **enviar el perfil a una persona concreta** con un clic (un solo susurro, sin balizas).
- Mantener el filtro por zona y el opt-in. Es 100% consent-based, pero requiere que el otro jugador esté a la vista.

## Opción C — Canal comunitario opt-in estrictamente local

- Si en futuras versiones Forever habilita los mensajes de addon en canales personalizados, crear un canal por zona (ej. `Soulbound-Forjaz`) al que solo se une quien activa el perfil, con límite de jugadores y cadencia baja.
- Requiere verificar límites de canales y evitar colisiones entre zonas.

## Opción D — Backend / web (descartado por ahora)

- Un servidor central permitiría matches por ciudad sin depender del canal de addons, pero introduces hosting, moderación y sincronización externa. Solo tiene sentido si las opciones locales no son viables en Forever.
