local T = require("test_helper")
local P = dofile("Soulbound/Protocol.lua")

-- Sanitization
T.assertEqual(P.Sanitize("  Hola|mundo~;con\0nulos  "), "Hola mundo con nulos", "sanitize delimiters")
T.assertEqual(P.Sanitize("abcdef", 3), "abc", "sanitize truncation")
T.assertEqual(P.Sanitize(nil), "", "sanitize nil")

-- Name normalization
T.assertEqual(P.NormalizeName("Sylvanas-MoonGuard"), "sylvanas", "strip realm")
T.assertEqual(P.NormalizeName("  Thrall "), "thrall", "trim and lowercase")
T.assertFalsy(P.NormalizeName(""), "empty name")

-- Encode / Decode roundtrip
for _, msgType in ipairs({ "HELLO", "PROFILE", "PING", "ACK", "LIKE", "PASS", "MATCH" }) do
    local raw, err = P.Encode(msgType, "Jaina-Proudmoore", "hola|~;mundo")
    T.assertTruthy(raw, "encode " .. msgType .. ": " .. tostring(err))
    T.assertTruthy(#raw <= P.MAX_MESSAGE, "within max length")
    local msg, derr = P.Decode(raw)
    T.assertTruthy(msg, "decode " .. msgType .. ": " .. tostring(derr))
    T.assertEqual(msg.version, P.VERSION, "version")
    T.assertEqual(msg.type, msgType, "type")
    T.assertEqual(msg.sender, "Jaina-Proudmoore", "sender")
    T.assertEqual(msg.payload, "hola mundo", "sanitized payload")
end

-- Invalid messages
local _, err = P.Encode("UNKNOWN", "Jaina", "")
T.assertEqual(err, "invalid type", "reject unknown type")
T.assertFalsy(P.Decode("9|HELLO|Jaina|"), "reject unsupported version")
T.assertFalsy(P.Decode("bad"), "reject malformed")
T.assertFalsy(P.Decode("1|HELLO|Jaina|" .. string.rep("x", 300)), "reject oversize")
T.assertFalsy(P.Decode("1|HELLO|Jaina|\0"), "reject null byte")

-- Profile roundtrip
local profile = {
    name = "Uther", level = 60, class = "Paladin", race = "Human",
    faction = "Alliance", zone = "Stormwind", guild = "La Hermandad",
    lookingFor = "Dungeons y raid", interests = "PvP, roleplay",
    bio = "Busco grupo para SM y conocer gente nueva",
}
local payload = P.SerializeProfile(profile)
local decoded, perr = P.DeserializeProfile(payload)
T.assertTruthy(decoded, "deserialize profile: " .. tostring(perr))
for key, value in pairs(profile) do
    T.assertEqual(decoded[key], value, "profile field " .. key)
end

-- Long bio must stay within the addon message limit
profile.bio = string.rep("a", 400)
local longMsg = P.Encode("HELLO", "Uther", P.SerializeProfile(profile))
T.assertTruthy(longMsg, "long profile encodes")
T.assertTruthy(#longMsg <= P.MAX_MESSAGE, "long profile fits limit")
