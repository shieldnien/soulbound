# Changelog

## [0.9.28] - 2026-12-29

- Perfil: ajuste de centrado del contenido dentro del contenedor con scroll.
- Descubrir: el scroll de la tarjeta ya no se reinicia al refrescar mientras ves la misma tarjeta.

## [0.9.27] - 2026-12-29

- Perfil: Guardar fuera del scroll (fijo abajo), y "Compartir mi perfil" al final del contenido.
- Elementos del perfil centrados.

## [0.9.26] - 2026-12-29

- Scrollbar con controles (arriba/abajo + arrastre) en Perfil y dentro de las tarjetas.
- La tarjeta de Mi Perfil ya no usa scroll interno: se estira según el contenido.

## [0.9.25] - 2026-12-29

- Perfil: elementos centrados (etiquetas, chips y campos).
- La zona se muestra siempre bajo el título del addon (no solo en Descubrir).
- Barra de scroll visual en la pestaña Perfil.

## [0.9.24] - 2026-12-29

- Perfil: la tarjeta propia usa el mismo diseño que Descubrir y se rellena con tus datos.
- La zona se muestra fuera del contenedor, bajo el título del addon.
- Guardar actualiza Busco/Intereses/Sobre mí en la tarjeta.

## [0.9.23] - 2026-12-29

- Perfil rediseñado: opciones seleccionables para Busco (Mazmorras/Amigos/Amor) e Intereses (Explorar/Fashion/RP/PVP/PVE/Descanso).
- Sobre mí como texto libre (máx. 240 caracteres).
- Pestaña Perfil con scroll.

## [0.9.22] - 2026-12-29

- Perfil: campos editables (Busco/Intereses/Sobre mí) visibles y recolocados junto a la vista previa de tarjeta.

## [0.9.21] - 2026-12-29

- Perfil: vista previa de tu propia tarjeta entre el botón superior y Guardar.
- Botones de Perfil (compartir/guardar) centrados.

## [0.9.20] - 2026-12-29

- Quitado el indicador "Devolver like" de las tarjetas.

## [0.9.19] - 2026-12-29

- Retrato con fondo negro y 4px más de separación respecto al texto inferior.

## [0.9.18] - 2026-12-29

- Corregido mapeo de clases en español (femenino) para iconos de clase en dummies/perfiles.
- 2 dummies nuevos (5 en total), incluyendo uno fuera de rango/no visible.
- Icono de facción a la izquierda del nombre y clase a la derecha del nivel (más cerca y visibles).
- Raza y zona se muestran en líneas separadas.
- Tarjeta y botones X/+ ajustados hacia arriba.

## [0.9.17] - 2026-12-29

- Tarjeta subida 6px.
- Cabecera superior: se quita el prefijo "Zona:" y se muestra la zona en amarillo estilo título WoW.

## [0.9.16] - 2026-12-29

- Icono de facción a la izquierda del nombre e icono de clase a la derecha del nivel.
- Botones X/+ subidos para separarlos de la barra inferior.
- Swipe: mantiene veredicto por izquierda/derecha y ahora permite arrastrar la tarjeta también en el eje Y.

## [0.9.15] - 2026-12-29

- Botones de acción simplificados a solo `X` y `+`.
- Iconos de clase y facción encima del nombre/nivel; se quitan clase y facción de la línea de texto inferior.

## [0.9.14] - 2026-12-29

- Rediseño visual de tarjeta (híbrido A+B): estilo WoW más limpio y moderno.
- Retrato más grande con marco sutil, nombre/meta jerárquicos y separador.
- Secciones de texto (Busca/Intereses/Bio) con etiquetas y scroll.

## [0.9.13] - 2026-12-29

- Corregidos controles de Me gusta/Pasar (ya no están invertidos): izquierda = Pasar, derecha = Me gusta (botones y swipe).
- Tarjeta rediseñada en columna: retrato más grande arriba y texto debajo.
- Área de texto con scroll (rueda de ratón) para descripciones largas.

## [0.9.12] - 2026-12-29

- Retrato cambiado de modelo 3D a 2D: usa `SetPortraitTexture` cuando la unidad es visible (target/mouseover/player en demo) y, si no, icono de clase como fallback.
- Elimina el solapamiento de modelos 3D entre tarjeta frontal y posterior.
- Perfil guarda `classToken` local para resolver icono de clase; fallback por nombre de clase (es/en).

## [0.9.11] - 2026-12-29

- La tarjeta posterior incluye modelo 3D/placeholder y mismos datos, pero queda totalmente cubierta por la tarjeta actual hasta que se arrastra/decide.
- Tarjeta frontal opaca para que no se transparenten datos de la carta de atrás.

## [0.9.10] - 2026-12-29

- Swipe: umbral de activación alineado con el indicador (60px) para que al soltar sí ejecute Like/Pasar.
- Tarjeta posterior: queda detrás de la principal (z-order) y muestra la misma estructura de datos/preview del siguiente candidato.

## [0.9.9] - 2026-12-29

- Compatibilidad Forever/1.12: fallback de argumento de botón (`arg1`) en handlers de mouse del swipe.

## [0.9.8] - 2026-12-29

- Swipe más fiable (captura por mouse down/up y drag) con indicador visual al activar; al soltar: izquierda = Like, derecha = Pasar.
- Durante el swipe se ve detrás la tarjeta del siguiente candidato (preview en el stack).

## [0.9.7] - 2026-12-29

- Gesto de swipe en la tarjeta de Descubrir: arrastrar a la izquierda da Like, arrastrar a la derecha da Pasar (con umbral y retorno al centro si no se completa).
- El modelo 3D de la tarjeta no captura el ratón, para que el gesto funcione sobre toda la tarjeta.

## [0.9.6] - 2026-12-29

- Contenedor global de la UI más estrecho (360px) para simular una vista móvil, con layout interno ajustado (pestañas, tarjeta/stack/modelo, perfil y filas).
- La ventana solo se arrastra desde el título "Soulbound" (área del label superior), para no interferir con futuros gestos de arrastre en las tarjetas.

## [0.9.5] - 2026-12-29

- Todos los botones de la UI usan estilo WoW (`UIPanelButtonTemplate`) con fallback seguro.

## [0.9.3] - 2026-12-29

- Eliminado el contador de tarjetas (`1/N`) y los contadores de cerca/tarjetas en la cabecera.

## [0.9.2] - 2026-12-29

- Bloque de Descubrir centrado también en vertical.
- Botón del minimapa arrastrable alrededor del minimapa (guarda posición).

## [0.9.1] - 2026-12-29

- Botón en el minimapa para abrir/cerrar Soulbound.
- Tarjeta y acciones de Descubrir centradas en el panel.

## [0.9.0] - 2026-12-29

- UI rediseñada con estilo WoW (opción híbrida segura): marco `DialogBox` con borde, cabecera estilo Blizzard, botón de cierre nativo, panel interior tipo inset y pestañas inferiores doradas.
- Botones de acción y filas con estilo más integrado al cliente.

## [0.8.1] - 2026-12-29

- Corregido parpadeo del modelo 3D: solo se recarga cuando cambia la tarjeta/unidad mostrada.

## [0.8.0] - 2026-12-29

- Saltos de línea de la interfaz cambiados a `|n` (formato WoW) y texto con ajuste de línea.
- Nuevo comando `/sb dummy`: crea perfiles ficticios locales (sin enviar nada) para probar el flujo completo.
- Tarjetas de Descubrir con vista previa 3D del personaje (`DressUpModel`, estilo RareScanner) integrada en la tarjeta.

## [0.7.2] - 2026-12-29

- Endurecida la construcción de la UI: los paneles se registran/ocultan antes de crear sus hijos para evitar elementos sueltos si falla una carga parcial.

## [0.7.1] - 2026-12-29

- Corregido error de inicialización en clientes donde `EditBox:SetHintText` no existe (`UI.lua`).
- Eliminados los botones de *Compartir con esta persona* y *Bloquear* de la tarjeta para dejar solo *Me gusta* / *Pasar*.
- Se oculta el marco de prueba visual antiguo (`SoulboundTestFrame`) si quedó visible de una versión anterior.

## [0.7.0] - 2026-12-29

- La pestaña **Cerca** pasa a llamarse **Descubrir** y muestra tarjetas tipo Tinder apiladas (una sobre otra).
- Las tarjetas de jugadores con perfil de Soulbound se guardan localmente y permanecen como descubrimientos mientras sigas en la misma zona.
- Estado simplificado con zona, gente cerca y número de tarjetas.

## [0.6.4] - 2026-12-29

- Eliminado el comando `/sb prueba` y su marco de diagnóstico visual.
- Toggle de *Compartir mi perfil* más claro (estado `[X]`/`[ ]` con color).
- Textos de pestañas más cortos y directos.

## [0.6.3] - 2026-12-29

- **Corrección de render de textos en Forever 1.60.1**: los textos ahora se crean con la plantilla de fuente de Blizzard (`GameFontNormal`/`GameFontNormalLarge`/`GameFontNormalSmall`) pasada a `CreateFontString`, sin llamar a `SetFont`/`GetFont`/`SetFontObject`. Esto evita textos invisibles o errores por fuentes secretas.
- Nuevo comando **`/sb prueba`**: muestra diagnósticos de la UI y una barra rosa de prueba visual para confirmar que el cliente renderiza texturas y fuentes.
- Nuevo comando **`/sb demo`** (solo local, sin enviar mensajes): inyecta un perfil cercano ficticio y un like recibido para probar el flujo completo (Cerca → Me gustas → devolver like → match + susurro) sin involucrar a nadie.
- Prueba de humo ampliada para cubrir `/sb prueba` y el modo demo.

## [0.6.2] - 2026-12-29

- **Corrección de la causa raíz de la interfaz vacía**: `Locale.lua` exponía `ns.L` como función, pero `UI.lua` y `Core.lua` accedían a los textos como tabla (`L.ADDON_TITLE`, `L.STATUS`...), por lo que **todos los textos eran `nil`** y la ventana quedaba como un rectángulo sin contenido. Ahora `ns.L` es una tabla con fallback a `esES`.
- Además, `MakeText` ya no usa `GameFontNormal` + `FontString:GetFont()` + `SetFont()` (que en Forever 1.60.1 puede devolver fuentes secretas): crea fuentes propias con `STANDARD_TEXT_FONT`, con fallback seguro.
- La ventana se oculta al crearse y la inicialización va protegida con `pcall`, mostrando cualquier error en el chat en vez de dejar un cuadrado vacío.
- Añadida prueba de humo de carga completa de los archivos con una API simulada.

## [0.6.0] - 2026-12-29

- **Likes acumulables tipo Tinder**: nueva pestaña *Me gustas (N)* con contador, lista persistente de likes recibidos y botones *Devolver like* / *Pasar*. La tarjeta de *Cerca* también marca si esa persona te dio like.
- **Match + susurro automático**: al devolver un like (desde *Me gustas*, *Cerca* o `/sb like`) se confirma el match y se abre automáticamente la ventana de susurro privado con esa persona.
- Corrección del flujo asimétrico: un `MATCH` entrante completa el match aunque los jugadores ya no estén a la vista; `RecordMatch` es idempotente para no duplicar avisos.
- `/sb likes` y contador de likes recibidos en `/sb estado`; migración del formato de likes guardados.

## [0.5.0] - 2026-12-29

- **Eliminadas todas las balizas y mensajes automáticos a canales**: no se envía nada a General, Comercio, `/say`, hermandad ni grupo; tampoco se lee el chat público.
- **Descubrimiento por cercanía visual**: escaneo pasivo de nombreplacas, objetivo y ratón cada segundo; la pestaña principal pasa a llamarse *Cerca de ti*.
- **Contacto privado explícito 1:1**: botón *Compartir con esta persona*; *Me gusta* envía un único susurro privado con tu perfil + like. Se ignoran perfiles/likes de no contactos y de otras zonas.
- Filtro estricto por zona y limpieza de cercanía al cambiar de zona, sin emitir ningún paquete.

## [0.4.0] - 2026-12-29

- El perfil local ahora **está activado por defecto** (opt-out): se comparte automáticamente solo dentro de tu zona actual, sin configuración previa.
- Migración de bases de datos anteriores a la v3 para activar el perfil; se puede desactivar en cualquier momento desde *Mi perfil* (`/sb perfil`).
- Textos de bienvenida y estado adaptados al nuevo comportamiento.

## [0.3.0] - 2026-12-29

- **Rediseño completo hacia descubrimiento por cercanía local**: eliminados `PING`, `ACK`, `/sb buscar` y toda difusión a hermandad/grupo/raid.
- Baliza `HELLO` opt-in dirigida solo a los canales locales integrados de la zona actual (IDs 1/2) con respaldo opcional por alcance `/say`; detección en tiempo de ejecución del código de resultado y estado visible en `/sb estado` y `/sb debug`.
- Filtro estricto por `GetZoneText()` (`Zone.lua`): los perfiles de otras zonas se descartan y se limpian al cambiar de zona; se ignoran likes no solicitados de fuera de zona.
- Cercanía pasiva por nombreplacas (`C_NamePlate.GetNamePlates`) para contar y priorizar gente visible sin enviar mensajes.
- Añadido `Zone.lua` y sus pruebas unitarias.

## [0.2.0] - 2026-12-29

- Descubrimiento activo: `/sb buscar` y botón *Buscar jugadores* envían `PING` a miembros conectados de hermandad/grupo/raid; quienes tienen el addon responden `PROFILE` (si comparten perfil) o `ACK` (sin datos personales).
- Bienvenida y apertura automática de la ventana en el primer inicio.
- Indicador de estado en Descubrir (jugadores detectados y visibilidad del propio perfil) y comando `/sb estado`.
- Registro de slash commands al cargar el archivo y font de respaldo para asegurar que los textos se vean en todos los clientes.

## [0.1.0] - 2026-12-29

- Base del repositorio para WoW Forever 1.60.1 (`Interface: 16001`, `AllowLoadGameType: forever`).
- Módulos `Locale`, `Protocol`, `Matches`, `Profile`, `Comm`, `UI` y `Core`.
- Perfil opt-in, difusión en hermandad/grupo/raid e intercambio por susurro.
- Ventana con pestañas Descubrir / Matches / Mi perfil y comandos `/sb`.
- Protocolo documentado, pruebas unitarias en Lua 5.1, script de empaquetado y CI con release automático.
