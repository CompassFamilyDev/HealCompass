local _, ns = ...
local locale = GetLocale()
if locale == "esMX" then locale = "esES" end
for k, v in pairs(ns.T[locale] or {}) do ns.L[k] = v end
ns.T = nil
