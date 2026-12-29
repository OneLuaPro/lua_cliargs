-- Pandoc filter for cliargs.html. It replaces each comment "api: name" in
-- cliargs.md.in by the documentation of this function, which stands above the
-- function in src/. A function without documentation, a function that is
-- missing on the page and a dead link are errors and stop the build.
--
-- Metadata: src = folder with the source code

local stringify = pandoc.utils.stringify

-- cliargs.lua replaces functions of cliargs/core.lua, so it comes last
local SOURCES = { "cliargs/core.lua", "cliargs.lua" }

local function fail (...)
   error("cliargs docs: " .. string.format(...), 0)
end

local function identifier (name)
   return (name:gsub("[^%w_]", "-"))
end

-- All functions of a file: name -> { arguments = "...", lines = { ... } }.
-- The documentation is the block of lines with "---" directly above.
local function readFunctions (path, functions)
   local lines = {}
   for line in assert(io.open(path, "r")):lines() do
      local text = line:match("^%s*%-%-%-(.*)$")
      local name, arguments = line:match("^%s*function%s+(c%a+:[%w_]+)%s*(%b())")
      if text then
         table.insert(lines, (text:gsub("^ ", "")))
      else
         if name and (#lines > 0 or not functions[name]) then
            functions[name] = { arguments = arguments, lines = lines }
         end
         lines = {}
      end
   end
end

-- Remove the common indentation of the lines
local function dedent (lines)
   local indent = math.huge
   for _, line in ipairs(lines) do
      if line:find("%S") then
         indent = math.min(indent, #line:match("^%s*"))
      end
   end
   local result = {}
   for i, line in ipairs(lines) do
      result[i] = line:sub(indent + 1)
   end
   return table.concat(result, "\n")
end

local function toBlocks (lines)
   local text = dedent(lines)
   -- [cli#name]() is a link to a function, [cli]() the module itself
   text = text:gsub("%[cli#([%w_]+)%]%(%)", function (name)
      return ("[`cli:%s`](#%s)"):format(name, identifier("cli:" .. name))
   end)
   text = text:gsub("%[cli%]%(%)", "`cli`")
   local blocks = pandoc.read(text, "gfm").blocks
   return blocks:walk({
      CodeBlock = function (block)
         if block.classes[1] == "bash" then
            block.classes = {}
            block.text = block.text:gsub("%$ %./script%.lua", "> lua script.lua")
         elseif #block.classes == 0 then
            block.classes = { "lua" }
         end
         return block
      end
   })
end

-- "union<nil, string>" and "array<nil, string>" are two results
local function typeName (text)
   text = text:gsub("array<(.-)>", "%1"):gsub("union<(.-)>", "%1")
   text = text:gsub("table<(.-)>", "table of %1s")
   text = text:gsub("|", " or "):gsub("bool$", "boolean"):gsub("%*", "any value")
   return (text:gsub("^cmd$", "command"))
end

local function definition (term, info, lines)
   local inlines = pandoc.Inlines({})
   if term then
      inlines:insert(pandoc.Code(term))
   end
   inlines:insert(pandoc.Span(info, { class = "values" }))
   return { inlines, { toBlocks(lines) } }
end

-- Documentation of one function: heading, signature, description, parameters
-- and results
local function describe (name, entry)
   if #entry.lines == 0 then
      fail("%s is not documented", name)
   end
   local description, parameters, results = {}, {}, {}
   local current = description
   for _, line in ipairs(entry.lines) do
      local tag, rest = line:match("^@(%a+)%s*(.*)$")
      if not tag then
         table.insert(current, line)
      elseif tag == "param" then
         local kind, key = rest:match("^(%b{})%s+(.+)$")
         if not kind then
            fail("%s: cannot read @param %s", name, rest)
         end
         current = { kind = kind:sub(2, -2), key = key }
         table.insert(parameters, current)
      elseif tag == "return" then
         current = { kind = rest:match("^{(.*)}$") or fail("%s: @return %s", name, rest) }
         table.insert(results, current)
      elseif tag == "example" then
         current = description
         table.insert(current, "")
      else
         fail("%s: unknown tag @%s", name, tag)
      end
   end

   -- the documented parameters have to be those of the function
   local names = {}
   for _, parameter in ipairs(parameters) do
      local key, default = parameter.key:match("^%[([%w_]+)=?(.-)%]$")
      parameter.optional = key ~= nil
      parameter.default = default ~= "" and default or nil
      parameter.key = key or parameter.key
      table.insert(names, parameter.key)
   end
   if "(" .. table.concat(names, ", ") .. ")" ~= entry.arguments then
      fail("%s: parameters are %s, documented are (%s)", name, entry.arguments,
           table.concat(names, ", "))
   end

   local blocks = pandoc.Blocks({
      pandoc.Header(2, pandoc.Code(name), { id = identifier(name) }),
      pandoc.CodeBlock(name .. entry.arguments, { class = "signature" })
   })
   blocks:extend(toBlocks(description))
   local list = {}
   for _, parameter in ipairs(parameters) do
      local info = typeName(parameter.kind)
      if parameter.default and parameter.default ~= "nil" then
         info = info .. ", optional, default: " .. parameter.default
      elseif parameter.optional then
         info = info .. ", optional"
      end
      table.insert(list, definition(parameter.key, info, parameter))
   end
   if #list > 0 then
      blocks:insert(pandoc.Header(3, "Parameters", { id = identifier(name) .. "-parameters" }))
      blocks:insert(pandoc.DefinitionList(list))
   end
   list = {}
   for _, result in ipairs(results) do
      table.insert(list, definition(nil, typeName(result.kind), result))
   end
   if #list > 0 then
      blocks:insert(pandoc.Header(3, "Results", { id = identifier(name) .. "-results" }))
      blocks:insert(pandoc.DefinitionList(list))
   end
   return blocks
end

local function insertFunctions (blocks, functions)
   local result = pandoc.Blocks({})
   for _, block in ipairs(blocks) do
      if block.t == "RawBlock" then
         for name in block.text:gmatch("<!%-%- api: (%S+) %-%->") do
            local entry = functions[name] or fail("there is no function %s", name)
            if entry.used then
               fail("%s is on the page twice", name)
            end
            entry.used = true
            result:extend(describe(name, entry))
         end
      else
         result:insert(block)
      end
   end
   for name, entry in pairs(functions) do
      if not entry.used then
         fail("%s is missing on the page", name)
      end
   end
   return result
end

local function checkLinks (doc)
   local ids = {}
   doc:walk({
      Header = function (header)
         if ids[header.identifier] then
            fail("two headings with the id %s", header.identifier)
         end
         ids[header.identifier] = true
      end
   })
   doc:walk({
      Link = function (link)
         local id = link.target:match("^#(.+)$")
         if id and not ids[id] then
            fail("no heading for the link #%s", id)
         elseif not id and not link.target:find("^https://") then
            local file = io.open(link.target, "r") or fail("no file %s", link.target)
            file:close()
         end
      end
   })
end

function Pandoc (doc)
   local functions = {}
   for _, name in ipairs(SOURCES) do
      readFunctions(stringify(doc.meta.src) .. "/" .. name, functions)
   end
   doc.blocks = insertFunctions(doc.blocks, functions)
   checkLinks(doc)
   doc.meta.src = nil
   return doc
end
