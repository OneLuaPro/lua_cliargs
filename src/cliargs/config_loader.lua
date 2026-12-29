local trim = require 'cliargs.utils.trim'

local function read_file(filepath)
  local f, err = io.open(filepath, "r")

  if not f then
    return nil, err
  end

  local contents = f:read('*all')

  f:close()

  return contents
end

return {
  FORMAT_LOADERS = {
    ["lua"]   = "from_lua",
    ["json"]  = "from_json",
    ["yaml"]  = "from_yaml",
    ["yml"]   = "from_yaml",
    ["ini"]   = "from_ini",
  },

  --- Load configuration from a Lua file that exports a table.
  from_lua = function(filepath)
    local file, err = loadfile(filepath)

    if not file and err then
      return nil, err
    end

    local ok, config_or_err = pcall(file)

    if not ok then
      return nil, config_or_err
    end

    return config_or_err
  end,

  --- Load configuration from a JSON file.
  ---
  --- Requires the "dkjson"[1] module to be present on the system. Get it with:
  ---
  ---     luarocks install dkjson
  ---
  --- [1] http://dkolf.de/src/dkjson-lua.fsl/home
  from_json = function(filepath)
    local src, config, _, err
    local json = require 'dkjson'

    src, err = read_file(filepath)

    if not src and err then
      return nil, err
    end

    config, _, err = json.decode(src)

    if err then
      return nil, err
    end

    return config
  end,

  --- Load configuration from an INI file.
  ---
  --- Requires the "inifile"[1] module to be present on the system. Get it with:
  ---
  ---     luarocks install inifile
  ---
  --- The INI file must contain a group that lists the default values. For
  --- example:
  ---
  ---     [cli]
  ---     quiet = true
  ---     compress = lzma
  ---
  --- The routine will automatically trim the values and cast boolean values
  --- ("true" and "false") into Lua booleans. You may opt out of this behavior
  --- by passing `true` to `no_cast`; the values are then returned the way
  --- inifile reads them. Note that inifile itself already turns `5` into a
  --- number, and `quiet=true` (without blanks) into a boolean.
  ---
  --- [1] http://docs.bartbes.com/inifile
  from_ini = function(filepath, group, no_cast)
    local inifile = require 'inifile'

    group = group or 'cli'

    assert(type(group) == 'string',
      'You must provide an INI group to read from.'
    )

    -- inifile raises an error if it can't open the file, so try that first
    local file, open_err = io.open(filepath, "r")

    if not file then
      return nil, open_err
    end

    file:close()

    local ok, config_or_err = pcall(inifile.parse, filepath)

    if not ok then
      return nil, config_or_err
    end

    local config = config_or_err[group]

    if not config then
      return nil, "No group '" .. group .. "' in " .. filepath
    end

    if not no_cast then
      for k, v in pairs(config) do
        -- inifile may have cast the value to a number or a boolean already
        if type(v) == 'string' then
          v = trim(v)

          if v == 'true' then
            v = true
          elseif v == 'false' then
            v = false
          end

          config[k] = v
        end
      end
    end

    return config
  end,

  --- Load configuration from a YAML file.
  ---
  --- Requires the "lyaml"[1] module to be present on the system. Get it with:
  ---
  ---     luarocks install lyaml
  ---
  --- [1] https://github.com/gvvaughan/lyaml
  from_yaml = function(filepath)
    local src, err
    local lyaml = require 'lyaml'

    src, err = read_file(filepath)

    if not src and err then
      return nil, err
    end

    local ok, config_or_err = pcall(lyaml.load, src)

    if not ok then
      return nil, config_or_err
    end

    return config_or_err
  end
}
