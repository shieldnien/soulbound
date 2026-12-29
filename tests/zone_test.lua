local T = require("test_helper")
local Z = dofile("Soulbound/Zone.lua")

-- Normalization and matching
T.assertEqual(Z.Normalize("  Forjaz "), "forjaz", "normalize zone")
T.assertTruthy(Z.Matches("Forjaz", "forjaz"), "case-insensitive zone match")
T.assertFalsy(Z.Matches("Forjaz", "Ventormenta"), "different zones do not match")
T.assertFalsy(Z.Matches("", ""), "empty zone never matches")

-- Strict zone filter
local candidates = {
    a = { name = "Ana", profile = { name = "Ana", zone = "Forjaz" } },
    b = { name = "Luis", profile = { name = "Luis", zone = "Ventormenta" } },
    c = { name = "Eva", zone = "Forjaz", profile = { name = "Eva" } },
    d = { name = "SinZona", profile = { name = "SinZona" } },
}
local inOrgrimmar = Z.FilterByZone(candidates, "Forjaz")
T.assertEqual(inOrgrimmar.a.name, "Ana", "keeps same-zone profile")
T.assertEqual(inOrgrimmar.c.name, "Eva", "keeps entry-level zone")
T.assertFalsy(inOrgrimmar.b, "drops other-zone profile")
T.assertFalsy(inOrgrimmar.d, "drops zone-less profile")
T.assertEqual(#Z.FilterByZone(candidates, ""), 0, "empty current zone yields none")
