local T = require("test_helper")
local M = dofile("Soulbound/Matches.lua")

local s = M.NewState()
T.assertFalsy(M.IsMatched(s, "Jaina"), "initially no match")
T.assertFalsy(M.GetDecision(s, "Jaina"), "initially no decision")
T.assertEqual(#M.GetMatches(s), 0, "empty matches")

-- Local LIKE first, then remote LIKE -> mutual
local r = M.Decide(s, "Jaina-Proudmoore", "LIKE", 1000)
T.assertFalsy(r.mutual, "like alone is not a match")
T.assertEqual(M.GetDecision(s, "Jaina"), "LIKE", "decision stored")

r = M.ReceiveLike(s, "Jaina", 1001)
T.assertTruthy(r.mutual, "remote like completes the match")
T.assertTruthy(M.IsMatched(s, "Jaina-Proudmoore"), "match recorded with normalized key")
T.assertEqual(#M.GetMatches(s), 1, "one match")

-- Remote LIKE first, then local LIKE -> mutual
r = M.ReceiveLike(s, "Thrall", 1002)
T.assertFalsy(r.mutual, "incoming like alone is not a match")
r = M.Decide(s, "Thrall", "LIKE", 1003)
T.assertTruthy(r.mutual, "local like completes the match")
T.assertEqual(#M.GetMatches(s), 2, "two matches")

-- PASS clears pending incoming like
r = M.ReceiveLike(s, "Sylvanas", 1004)
T.assertFalsy(r.mutual, "incoming like pending")
M.Decide(s, "Sylvanas", "PASS", 1005)
r = M.ReceiveLike(s, "Sylvanas", 1006)
T.assertFalsy(r.mutual, "no match after pass")
T.assertTruthy(r.ignored, "incoming like ignored after pass")

-- RecordMatch and Reset
M.RecordMatch(s, "Varian", 1007)
T.assertTruthy(M.IsMatched(s, "Varian"), "recorded match")
T.assertEqual(#M.GetMatches(s), 3, "three matches")
M.Reset(s)
T.assertEqual(#M.GetMatches(s), 0, "reset clears matches")
T.assertFalsy(M.GetDecision(s, "Jaina"), "reset clears decisions")
