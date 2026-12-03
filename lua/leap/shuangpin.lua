-- 小鹤双拼支持（本土化层，不动上游核心）。
--
-- 原理：leap 的 2 字符输入天然契合双拼（2 键 = 1 音节）。当用户输入的
-- 两个字符构成合法小鹤双拼码时，把「该音节对应的全部汉字」作为一个
-- 候选集合注入搜索 pattern，与原字符类取并集——纯英文环境零影响。

local xhe = require('leap.data.xhe_table')

local api = vim.api

local M = {}

-- 预构建：首字母 -> 该声母键下所有双拼码的汉字并集（用于首键 preview）。
local initial_chars = nil

-- 按 UTF-8 字符切分多字节字符串（vim.split(s,'') 会按字节切碎汉字）。
local function utf8_chars(s)
  return vim.fn.split(s, '\\zs')
end

-- 预构建：汉字 -> { 双拼码 }（多音字有多个码）。用于 preview 时按韵母键分组。
local char_codes = nil

local function build_char_codes()
  char_codes = {}
  for code, chars in pairs(xhe) do
    for _, c in ipairs(utf8_chars(chars)) do
      char_codes[c] = char_codes[c] or {}
      table.insert(char_codes[c], code)
    end
  end
end

local function build_initial_chars()
  initial_chars = {}
  for code, chars in pairs(xhe) do
    local k = code:sub(1, 1)
    local cur = initial_chars[k] or {}
    local seen = {}
    for _, c in ipairs(cur) do seen[c] = true end
    for _, c in ipairs(utf8_chars(chars)) do
      if not seen[c] then
        seen[c] = true
        table.insert(cur, c)
      end
    end
    initial_chars[k] = cur
  end
end

-- 判断两键是否构成合法小鹤双拼码。
local function is_code(in1, in2)
  return in1 and in2
    and in1:match('^[a-z]$') and in2:match('^[a-z]$')
    and xhe[in1 .. in2] ~= nil
end

-- 返回双拼码对应的汉字列表（array of chars），无则 nil。
function M.hanzi_for_code(in1, in2)
  if not is_code(in1, in2) then return nil end
  return utf8_chars(xhe[in1 .. in2])
end

-- 首键 preview：in1 是声母/零声母键时，返回其下全部汉字（可能很大）。
function M.hanzi_for_initial(in1)
  if not (in1 and in1:match('^[a-z]$')) then return nil end
  if not initial_chars then build_initial_chars() end
  return initial_chars[in1]
end

-- 返回汉字在「指定声母键 in1」下对应的韵母双拼键（sublist 分组的 key）。
-- 例：in1='j'，字「旧」（jiu，码 jq）→ 返回 'q'；字「家」（jia，码 jx）→ 'x'。
-- 多音字可能有多个码，返回属于 in1 声母键的那个码的第二键。无则 nil。
function M.final_key_for(in1, char)
  if not char_codes then build_char_codes() end
  local codes = char_codes[char]
  if not codes then return nil end
  for _, code in ipairs(codes) do
    if code:sub(1, 1) == in1 then
      return code:sub(2, 2)
    end
  end
  return nil
end

-- 判断一个字符是否属于某双拼码的汉字集合（用于 sublist 归类）。
function M.matches(in1, in2, char)
  local chars = xhe[in1 and in2 and (in1 .. in2) or '']
  if not chars then return false end
  -- chars 是多字节字符串，直接查找子串（汉字间无歧义，子串即成员）。
  return chars:find(char, 1, true) ~= nil
end

M.is_code = is_code

--- 返回汉字的所有双拼码（多音字可能有多个）。
--- @param char string 单个汉字
--- @return string[]|nil 码数组，如 {'de', 'di'}
function M.codes_for_char(char)
  if not char_codes then build_char_codes() end
  return char_codes[char]
end

return M
