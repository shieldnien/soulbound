# Hoja de ruta

La v0.6.0 fija el modelo acordado: **cercanía visual, cero anuncios en canales, likes acumulables tipo Tinder y contacto privado uno a uno con apertura automática de susurro al hacer match**.

## Opción A — Pulir la experiencia de cercanía (recomendada)

- Mostrar más datos en la tarjeta de alguien cercano sin perfil (ej. nivel objetivo si se puede leer sin secretos, o indicador «a la vista / hace X s»).
- Añadir botón en el minimapa, iconos de corazón/cruz, animación y sonido de match.
- Ajustar el tiempo de caducidad de «cerca» y la frecuencia de escaneo según pruebas reales en Forjaz/Ventormenta.
- Mostrar el perfil de quien te dio like directamente en la pestaña *Me gustas* (sin tener que buscarlo en *Cerca*).
- Publicar la versión estable en CurseForge / Wago.

## Opción B — Mejorar el descubrimiento pasivo

- Ampliar fuentes pasivas sin enviar nada: eventos de combate/chat propios (`CHAT_MSG_SAY` sigue siendo lectura de chat público, descartada por decisión de diseño), o integración opcional con el objetivo del grupo.
- Recordatorio automático en la UI si *Nombreplacas de jugadores amistosos* está desactivada (leyendo `C_CVar.GetCVar`), para que el usuario sepa por qué no ve a nadie.

## Opción C — Perfil más rico y filtros

- Campos adicionales (nivel buscado, rol, horario, idioma), compatibilidad de intereses y filtros en la lista de cercanía.
- Todo sigue siendo privado 1:1 y sin tocar canales.

## Descartado por ahora

- `PING` masivos, difusión a hermandad/grupo, balizas en General/Comercio o `/say`, escaneo de chat público y backend central.
