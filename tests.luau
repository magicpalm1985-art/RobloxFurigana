local Ruby = require("./Furigana")
local cases = {
    {"", "", ""},
    {"東京（とうきょう）へ", "東京へ", "東京:とうきょう"},
    {"森(もり)と雨（あめ）", "森と雨", "森:もり|雨:あめ"},
    {"日（ひ）本（ほん）", "日本", "日:ひ|本:ほん"},
    {"山（やま", "山（やま", ""},
    {"人（NPC）", "人（NPC）", ""},
    {"Go (now)", "Go (now)", ""},
    {"🌸\n花（はな）", "🌸\n花", "花:はな"},
    {"雨（）", "雨（）", ""},
    {"山々（やまやま）", "山々", "山々:やまやま"},
}
for i, case in ipairs(cases) do
    local parts, annotated = Ruby.parse(case[1])
    local plain, readings = "", {}
    for _, part in ipairs(parts) do
        plain ..= part.base
        if part.ruby then table.insert(readings, part.base .. ":" .. part.ruby) end
    end
    assert(plain == case[2] and table.concat(readings, "|") == case[3] and annotated == (case[3] ~= ""), tostring(i))
end
print(#cases, "parser checks passed")
