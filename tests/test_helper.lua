local M = {}

function M.assertEqual(actual, expected, message)
    if actual ~= expected then
        error(string.format("%s (expected %s, got %s)",
            message or "assertion failed", tostring(expected), tostring(actual)), 2)
    end
end

function M.assertTruthy(value, message)
    if not value then
        error(message or "expected truthy value", 2)
    end
end

function M.assertFalsy(value, message)
    if value then
        error(message or "expected falsy value", 2)
    end
end

return M
