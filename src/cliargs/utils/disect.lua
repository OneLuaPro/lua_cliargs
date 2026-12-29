local split = require('cliargs.utils.split')

-- a key ends at a space, a comma or a "="
local RE_ADD_COMMA = "^(%-[^%s,=]+)%s%-%-"
local RE_ADJUST_DELIMITER = "(%-%-?[^%s,=]+)%s"

-- parameterize the key if needed, possible variations:
--
--     -key
--     -key VALUE
--     -key=VALUE
--
--     -key, --expanded
--     -key, --expanded VALUE
--     -key, --expanded=VALUE
--
--     -key --expanded
--     -key --expanded VALUE
--     -key --expanded=VALUE
--
--     --expanded
--     --expanded VALUE
--     --expanded=VALUE
local function disect(key)
  local k, ek, v, _

  -- if there is no comma, between short and extended, add one
  key = key:gsub(RE_ADD_COMMA, "%1, --", 1)

  -- replace space delimiting the value indicator by "="
  --
  --     -key VALUE => -key=VALUE
  --     --expanded-key VALUE => --expanded-key=VALUE
  if not key:find("=") then
    key = key:gsub(RE_ADJUST_DELIMITER, "%1=", 1)
  end

  -- if there is no "=", then append one
  if not key:find("=") then
    key = key .. "="
  end

  -- get value
  _, _, v = key:find(".-%=(.+)")

  -- get key(s), remove spaces
  key = split(key, "=")[1]:gsub(" ", "")

  -- get short key & extended key
  _, _, k = key:find("^%-([^-][^%s,]*)")
  _, _, ek = key:find("%-%-(.+)$")

  if v == "" then
    v = nil
  end

  return k,ek,v
end

return disect