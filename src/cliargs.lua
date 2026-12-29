-- luacheck: ignore 212

local core = require('cliargs.core')()
local unpack = _G.unpack or table.unpack -- luacheck: compat
local pack = table.pack or function(...) return { n = select('#', ...), ... } end -- luacheck: compat

local cli = setmetatable({},{ __index = core })

--- Parse the process arguments table.
---
--- If the user invoked a command, the results of its handler are returned
--- instead, see [cli#command]().
---
--- @param {table<string>} [arguments=_G.arg]
---        The list of arguments to parse. Defaults to the global `arg` table
---        which contains the arguments the process was started with.
---
--- @param {bool} [no_cleanup=false]
---        By default the library unloads itself, see [cli#cleanup](), because it
---        is only needed once. Set this to true to parse again later.
---
--- @return {table}
---         A table containing all the arguments, options, flags,
---         and splat arguments that were specified or had a default
---         (where applicable). Options are stored by both of their keys.
---
--- @return {array<nil, string>}
---         If a parsing error has occurred. Note that the --help option is
---         also considered an error, the message is then the help listing.
function cli:parse(arguments, no_cleanup)
  if not no_cleanup then
    cli:cleanup()
  end

  -- `#` is undefined for a table with a nil hole (e.g. the `nil, err`
  -- returned on a parsing error), so use pack/unpack's explicit `n`
  -- instead of relying on the table's border to reconstruct the count.
  local out = pack(core.parse(self, arguments))

  return unpack(out, 1, out.n)
end

--- Clean up the entire module (unload the scripts) as it's expected to be
--- discarded after use. It removes every module from `package.loaded` whose name
--- contains "cliargs". [cli#parse]() must not be called afterwards; a new
--- `require` returns a fresh parser.
function cli:cleanup()
  for k, v in pairs(package.loaded) do
    if (v == cli) or (k:match('cliargs')) then
      package.loaded[k] = nil
    end
  end

  cli = nil
end

cli.VERSION = "3.0.2"

return cli
