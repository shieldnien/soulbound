local ADDON_NAME, ns = ...

local L = {
    esES = {
        ADDON_TITLE = "Soulbound",
        TAB_DISCOVER = "Descubrir",
        TAB_MATCHES = "Matches",
        TAB_PROFILE = "Mi perfil",
        LIKE = "Me gusta",
        PASS = "Pasar",
        BLOCK = "Bloquear",
        SAVE = "Guardar",
        WHISPER = "Susurrar",
        NO_CANDIDATES = "Todavía no hay perfiles para mostrar.\\n\\nPulsa 'Buscar jugadores' para preguntar a tu hermandad/grupo quién tiene Soulbound, activa 'Compartir mi perfil' en Mi perfil, o usa /sb like <jugador>.",
        SEARCH_PLAYERS = "Buscar jugadores",
        DISCOVERY_STATUS = "Con Soulbound: %d · Comparten perfil: %d · Tu perfil: %s",
        PRIVATE = "privado",
        PUBLIC = "público",
        INTRO = "¡Bienvenido a Soulbound! Abre /sb, pulsa 'Buscar jugadores' y activa 'Compartir mi perfil' en la pestaña Mi perfil para que otros te vean.",
        STATUS = "Perfil: %s · Perfiles conocidos: %d · Jugadores con Soulbound detectados: %d · Matches: %d",
        SEARCH_STARTED = "Buscando jugadores con Soulbound en tu hermandad y grupo...",
        SEARCH_NONE = "No se encontraron jugadores con Soulbound en tu hermandad ni grupo.",
        NO_MATCHES = "Aún no tienes matches. Cuando a alguien le gustes de vuelta, aparecerá aquí.",
        SHARE_PROFILE = "Compartir mi perfil (opt-in)",
        BIO_LABEL = "Sobre mí",
        INTERESTS_LABEL = "Intereses (separados por coma)",
        LOOKING_FOR_LABEL = "Busco (ej. amigos, dungeons, raid, roleplay)",
        LOOKING_FOR = "Busca",
        INTERESTS = "Intereses",
        LEVEL = "Nivel",
        MATCH_FOUND = "¡Match con %s! Puedes susurrarle con /w %s",
        INCOMING_LIKE = "%s te ha dado like. Usa /sb like %s para hacer match.",
        PROFILE_SAVED = "Perfil guardado.",
        PROFILE_DISABLED = "Perfil privado: nadie verá tus datos hasta que actives 'Compartir mi perfil'.",
        BLOCKED = "%s ha sido bloqueado.",
        NOT_OPTED_IN = "Activa 'Compartir mi perfil' antes de difundir tu perfil.",
        HELP = "Comandos: /sb | /sb buscar | /sb estado | /sb perfil | /sb like <jugador> | /sb pasar <jugador> | /sb limpiar | /sb ayuda",
        CLEARED = "Historial local de decisiones borrado.",
        UNKNOWN_PLAYER = "No se encontró el perfil de %s.",
        SELF_LIKE = "No puedes darte like a ti mismo.",
        CHAT_PREFIX = "Soulbound",
    },
    enUS = {
        ADDON_TITLE = "Soulbound",
        TAB_DISCOVER = "Discover",
        TAB_MATCHES = "Matches",
        TAB_PROFILE = "My profile",
        LIKE = "Like",
        PASS = "Pass",
        BLOCK = "Block",
        SAVE = "Save",
        WHISPER = "Whisper",
        NO_CANDIDATES = "No profiles to show yet.\\n\\nClick 'Find players' to ask your guild/party who runs Soulbound, enable 'Share my profile' in My profile, or use /sb like <player>.",
        SEARCH_PLAYERS = "Find players",
        DISCOVERY_STATUS = "With Soulbound: %d · Sharing profile: %d · Your profile: %s",
        PRIVATE = "private",
        PUBLIC = "public",
        INTRO = "Welcome to Soulbound! Open /sb, click 'Find players' and enable 'Share my profile' on the My profile tab so others can see you.",
        STATUS = "Profile: %s · Known profiles: %d · Players with Soulbound found: %d · Matches: %d",
        SEARCH_STARTED = "Looking for Soulbound users in your guild and party...",
        SEARCH_NONE = "No Soulbound users found in your guild or party.",
        NO_MATCHES = "No matches yet. When someone likes you back, they will show up here.",
        SHARE_PROFILE = "Share my profile (opt-in)",
        BIO_LABEL = "About me",
        INTERESTS_LABEL = "Interests (comma separated)",
        LOOKING_FOR_LABEL = "Looking for (e.g. friends, dungeons, raid, roleplay)",
        LOOKING_FOR = "Looking for",
        INTERESTS = "Interests",
        LEVEL = "Level",
        MATCH_FOUND = "It's a match with %s! Whisper them with /w %s",
        INCOMING_LIKE = "%s liked you. Use /sb like %s to match.",
        PROFILE_SAVED = "Profile saved.",
        PROFILE_DISABLED = "Private profile: nobody will see your data until you enable 'Share my profile'.",
        BLOCKED = "%s has been blocked.",
        NOT_OPTED_IN = "Enable 'Share my profile' before broadcasting it.",
        HELP = "Commands: /sb | /sb buscar | /sb estado | /sb profile | /sb like <player> | /sb pass <player> | /sb limpiar | /sb help",
        CLEARED = "Local decision history cleared.",
        UNKNOWN_PLAYER = "Could not find a profile for %s.",
        SELF_LIKE = "You cannot like yourself.",
        CHAT_PREFIX = "Soulbound",
    },
}

local locale = "esES"
if type(GetLocale) == "function" then
    local clientLocale = GetLocale()
    if L[clientLocale] then
        locale = clientLocale
    end
end

ns.L = function(key)
    return (L[locale] and L[locale][key]) or L.esES[key] or key
end
