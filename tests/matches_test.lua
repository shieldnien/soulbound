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

-- Remote LIKE first accumulates, then local LIKE -> mutual
r = M.ReceiveLike(s, "Thrall", 1002)
T.assertFalsy(r.mutual, "incoming like alone is not a match")
T.assertTruthy(M.HasIncomingLike(s, "Thrall"), "incoming like is stored")
local pending = M.GetIncomingLikes(s)
T.assertEqual(#pending, 1, "one pending like")
T.assertEqual(pending[1].name, "Thrall", "pending like keeps display name")
T.assertEqual(pending[1].since, 1002, "pending like keeps timestamp")

-- Multiple likes accumulate
M.ReceiveLike(s, "Sylvanas", 1004)
T.assertEqual(#M.GetIncomingLikes(s), 2, "likes accumulate")

r = M.Decide(s, "Thrall", "LIKE", 1003)
T.assertTruthy(r.mutual, "local like completes the match")
T.assertFalsy(M.HasIncomingLike(s, "Thrall"), "consumed like leaves pending list")
T.assertEqual(#M.GetIncomingLikes(s), 1, "other pending like remains")
T.assertEqual(#M.GetMatches(s), 2, "two matches")

-- Dismissing a pending like
T.assertTruthy(M.DismissIncomingLike(s, "Sylvanas"), "dismiss like")
T.assertEqual(#M.GetIncomingLikes(s), 0, "pending list empty")
T.assertEqual(M.GetDecision(s, "Sylvanas"), "PASS", "dismiss records pass")

-- PASS clears pending incoming like
r = M.ReceiveLike(s, "Sylvanas", 1004)
T.assertFalsy(r.mutual, "incoming like pending")
M.Decide(s, "Sylvanas", "PASS", 1005)
r = M.ReceiveLike(s, "Sylvanas", 1006)
T.assertFalsy(r.mutual, "no match after pass")
T.assertTruthy(r.ignored, "incoming like ignored after pass")

-- Duplicate incoming like is ignored (does not spam notifications)
M.ReceiveLike(s, "Varian", 1006)
T.assertTruthy(M.ReceiveLike(s, "Varian", 1007).ignored, "duplicate like ignored")
T.assertEqual(#M.GetIncomingLikes(s), 1, "still one pending like")

-- RecordMatch and Reset
T.assertTruthy(M.RecordMatch(s, "Varian", 1008), "recorded match")
T.assertFalsy(M.RecordMatch(s, "Varian", 1009), "recording same match is idempotent")
T.assertTruthy(M.IsMatched(s, "Varian"), "recorded match")
T.assertEqual(#M.GetMatches(s), 3, "three matches")
M.Reset(s)
T.assertEqual(#M.GetMatches(s), 0, "reset clears matches")
T.assertEqual(#M.GetIncomingLikes(s), 0, "reset clears incoming likes")
T.assertFalsy(M.GetDecision(s, "Jaina"), "reset clears decisions")
