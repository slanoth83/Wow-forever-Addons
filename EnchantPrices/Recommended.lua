-- Wowhead WoW Forever enchant guides (level 60 PvE), picks per class/spec/slot, best first.
-- "s123" = recipe spell, "i123" = item (armor kit, arcanum, libram); matched to OneForAll.ENCHANT_OPTIONS.
-- Source: wowhead.com/forever/guide/classes/<class>/<spec>/enchants-consumables-pve-<role> (checked 2026-12-16)
local _, ns = ...
ns.WH_PICKS = {
  DRUID = {
    ["Balance"] = { chest = { "i252487" }, feet = { "i252487" }, hands = { "s1213626", "s1248645" }, head = { "i18330" }, legs = { "i18330" }, twohand = { "s1219580", "s1248607" }, weapon = { "s1248805", "s22749" }, wrist = { "s1220624" } },
    ["Feral (Bear)"] = { back = { "s20015" }, chest = { "i15564", "s20026" }, feet = { "i15564" }, hands = { "i15564", "i252488" }, head = { "i11646" }, legs = { "i15564" }, neck = { "s1249060" }, shoulder = { "i18182" }, twohand = { "s1248760", "s27837" }, weapon = { "s1248760", "s27837" }, wrist = { "s1248665", "s20011" } },
    ["Feral (Cat)"] = { back = { "s1219587", "s13882", "s20015" }, chest = { "s20025", "s13941", "i15564" }, feet = { "s20023", "s13935", "s1328948" }, hands = { "s20012", "s13815", "i15564" }, head = { "i11647", "i18329", "i11646" }, legs = { "i11647", "i252488", "i15564" }, neck = { "s1249059", "s1249019" }, shoulder = { "i18182", "i18172" }, twohand = { "s20030" }, weapon = { "s20030" }, wrist = { "s1248599", "s1248500", "s20011" } },
    ["Restoration"] = { back = { "s20014", "s20015" }, chest = { "s20025", "i252487" }, feet = { "s1328948", "s20024", "i252487" }, hands = { "s1219578", "s1219579", "i252487" }, head = { "i11622", "i18330" }, legs = { "i11622" }, neck = { "s1249058", "s1249057" }, offhand = { "s1219578", "s1219579" }, twohand = { "s1248757", "s1248636" }, weapon = { "s1248757", "s22750" }, wrist = { "s23802", "s1248498" } },
  },
  HUNTER = {
    ["Beast Mastery"] = { back = { "s1219587" }, chest = { "s20025" }, feet = { "s20023" }, hands = { "s20012" }, head = { "i18329" }, legs = { "i18329" }, neck = { "s1249059" }, ranged = { "i10548" }, twohand = { "s27837" }, weapon = { "s27837" }, wrist = { "s1248599" } },
    ["Marksmanship"] = { back = { "s1219587" }, chest = { "s20025" }, feet = { "s20023" }, hands = { "s20012" }, head = { "i11647" }, legs = { "i11647" }, neck = { "s1249059" }, ranged = { "i10548" }, twohand = { "s27837" }, weapon = { "s27837" }, wrist = { "s1248599" } },
    ["Survival"] = { back = { "s1219587" }, chest = { "s20025" }, feet = { "s20023" }, hands = { "s13948" }, head = { "i18329" }, legs = { "i18329" }, neck = { "s1249059" }, ranged = { "i10548" }, twohand = { "s27837" }, weapon = { "s27837" }, wrist = { "s1248599" } },
  },
  MAGE = {
    ["Arcane"] = { chest = { "i252487", "s20028" }, feet = { "i252487", "s1328948" }, hands = { "s1219579", "i252487", "s1213626" }, head = { "i18330" }, legs = { "i18330", "i252487" }, neck = { "s1249057" }, offhand = { "s1219579" }, twohand = { "s1219580", "s1248805" }, weapon = { "s1219580", "s1248805" }, wrist = { "s1220624", "s1248661" } },
    ["Fire"] = { chest = { "i252487" }, feet = { "i252487", "s1328948" }, hands = { "s1219579", "i252487", "s13948" }, head = { "i18330" }, legs = { "i18330", "i252487" }, neck = { "s1249057" }, offhand = { "s1219579" }, twohand = { "s1219580", "s1248805" }, weapon = { "s1219580", "s1248805" }, wrist = { "s1220624" } },
    ["Frost"] = { chest = { "s20028" }, feet = { "s1328948" }, hands = { "s1219579", "s13948" }, head = { "i18330" }, legs = { "i18330" }, neck = { "s1249057" }, offhand = { "s1219579" }, twohand = { "s1219580" }, weapon = { "s1248805" }, wrist = { "s1220624" } },
  },
  PALADIN = {
    ["Holy"] = { back = { "s20014" }, chest = { "s20028", "i252487" }, feet = { "i252487", "s1328948" }, hands = { "s1219579", "i252487", "s13948" }, head = { "i18330" }, legs = { "i18330" }, neck = { "s1249058" }, offhand = { "s1219579" }, shield = { "s1219579" }, twohand = { "s1248636", "s1248805" }, weapon = { "s1248805" }, wrist = { "s23802", "s1248498" } },
    ["Protection"] = { chest = { "s20026", "i15564", "i252436" }, feet = { "s20020", "i15564", "i252436" }, hands = { "i15564", "s20012", "i252436" }, head = { "i11646" }, legs = { "i11646", "i15564", "i252436" }, neck = { "s1249060", "s1249059", "s1249057" }, shield = { "s20017", "s13689", "i6042" }, shoulder = { "i18182", "i18172" }, twohand = { "s23800", "s1248760", "s1248805" }, weapon = { "s23800", "s1248760", "s1248805" }, wrist = { "s1248665", "s20011", "s7782" } },
    ["Retribution"] = { back = { "s1219587" }, chest = { "s20025" }, feet = { "s20023", "i252487" }, hands = { "s1213622", "s13948", "s20013" }, head = { "i18329", "i18330" }, legs = { "i18329", "i18330" }, neck = { "s1249057", "s1249019" }, twohand = { "s20034", "s1219580", "i6043" }, weapon = { "s20034", "s1219580", "i6043" }, wrist = { "s1220624", "s20010" } },
  },
  PRIEST = {
    ["Discipline"] = { back = { "s20014" }, chest = { "s20025", "i252487" }, feet = { "s1328948", "i252487" }, hands = { "s1219579", "s13948", "i252487" }, head = { "i11622", "i18330" }, legs = { "i11622" }, neck = { "s1249058" }, offhand = { "s1219579" }, twohand = { "s1248757", "s1248636" }, weapon = { "s1248757" }, wrist = { "s23802", "s1248498" } },
    ["Holy"] = { back = { "s20014", "s13746" }, chest = { "s20025", "i252487", "s13663" }, feet = { "s1328948", "i252487", "s13687" }, hands = { "s1219579", "s13948", "i252487" }, head = { "i11649", "i18330" }, legs = { "i11649", "i18330" }, neck = { "s1249058" }, offhand = { "s1219579" }, twohand = { "s1248757", "s1248636" }, weapon = { "s1248757" }, wrist = { "s23802", "s1248498", "s13642" } },
    ["Shadow"] = { back = { "s20014", "s13522" }, chest = { "i252487" }, feet = { "i252487", "s1328948" }, hands = { "s1219579", "i252487" }, head = { "i18330" }, legs = { "i18330", "i252487" }, neck = { "s1249057" }, offhand = { "s1219579" }, shoulder = { "i18173" }, twohand = { "s1219580" }, weapon = { "s22749", "s1248757" }, wrist = { "s1220624" } },
  },
  ROGUE = {
    ["Assassination"] = { back = { "s1219587" }, chest = { "s20025", "s1254965" }, feet = { "s1328948", "s20023" }, hands = { "s20012" }, head = { "i11647", "i18329" }, legs = { "i11647", "i18329" }, neck = { "s1249059" }, weapon = { "s20034", "s23800" }, wrist = { "s1248599" } },
    ["Combat"] = { back = { "s1219587" }, chest = { "s20025", "s1254965" }, feet = { "s1328948", "s20023" }, hands = { "s20012" }, head = { "i11647", "i18329" }, legs = { "i11647", "i18329" }, neck = { "s1249059" }, weapon = { "s20034", "s23800" }, wrist = { "s1248599" } },
    ["Subtlety"] = { back = { "s1219587" }, chest = { "s20025", "s1254965" }, feet = { "s1328948", "s20023" }, hands = { "s20012" }, head = { "i11647", "i18329" }, legs = { "i11647", "i18329" }, neck = { "s1249059" }, weapon = { "s20034", "s23800" }, wrist = { "s1248599" } },
  },
  SHAMAN = {
    ["Elemental"] = { chest = { "s1254966" }, feet = { "s1254966", "s1328948" }, hands = { "s1219579", "s1220623", "s1248645" }, head = { "i18330" }, legs = { "i18330" }, neck = { "s1249057" }, offhand = { "s1219579", "s1220623" }, twohand = { "s1248805", "s1219580" }, weapon = { "s1248805", "s1219580" }, wrist = { "s1220624" } },
    ["Enhancement"] = { head = { "i18329" }, legs = { "i18329" }, twohand = { "s20034", "s1219580" }, weapon = { "s20034", "s1219580" } },
    ["Restoration"] = { back = { "s20014", "s20015" }, chest = { "s20025", "i252487" }, feet = { "s1328948" }, hands = { "s1219579", "i252487", "s25079" }, head = { "i18330" }, legs = { "i18330" }, neck = { "s1249058", "s1249057" }, offhand = { "s1219579" }, twohand = { "s1248636" }, weapon = { "s1248757", "s22750" }, wrist = { "s23802", "s1248498" } },
  },
  WARLOCK = {
    ["Affliction"] = { back = { "s20014", "s13746" }, chest = { "i252487", "s20028", "i252436" }, feet = { "s1328948", "i252487" }, hands = { "i252487", "s1219577", "s13948" }, head = { "i18330" }, legs = { "i18330", "i252487" }, neck = { "s1249057" }, offhand = { "s1219577" }, twohand = { "s1219580", "s1248607", "s1248805" }, weapon = { "s1248805", "s7793" }, wrist = { "s1220624", "s1248498", "s1248458" } },
    ["Demonology"] = { back = { "s20014", "s13746" }, chest = { "i252487", "s20028", "i252436" }, feet = { "s1328948", "i252487" }, hands = { "s13948", "i252487", "s1219577" }, head = { "i18330" }, legs = { "i18330", "i252487" }, neck = { "s1249057" }, offhand = { "s1219577" }, twohand = { "s1219580", "s1248607", "s1248805" }, weapon = { "s1248805", "s7793" }, wrist = { "s1220624", "s1248498", "s1248458" } },
    ["Destruction"] = { back = { "s20014", "s13746" }, chest = { "i252487", "s20028", "i252436" }, feet = { "s1328948", "i252487" }, hands = { "s13948", "i252487", "s1219577" }, head = { "i18330" }, legs = { "i18330", "i252487" }, neck = { "s1249057" }, offhand = { "s1219577" }, twohand = { "s1219580", "s1248607", "s1248805" }, weapon = { "s1248805", "s7793" }, wrist = { "s1220624", "s1248498", "s1248458" } },
  },
  WARRIOR = {
    ["Arms"] = { back = { "s1219587" }, chest = { "s20025", "s13941", "i252437" }, feet = { "s1328948", "s20023", "i252437" }, hands = { "s1248640", "s20013", "i252437" }, head = { "i18329", "i11645" }, legs = { "i18329", "i11645", "i252437" }, neck = { "s1249019" }, shoulder = { "i18182", "i18172" }, twohand = { "s20034", "s20030", "i6043" }, weapon = { "s20034", "s20030", "i6043" }, wrist = { "s20010", "s7782", "s13661" } },
    ["Fury"] = { back = { "s1219587" }, chest = { "s20025" }, feet = { "s1328948" }, hands = { "s20013" }, head = { "i18329" }, legs = { "i18329" }, neck = { "s1249019" }, shoulder = { "i18182" }, twohand = { "s20034" }, weapon = { "s20034" }, wrist = { "s20010" } },
    ["Protection"] = { chest = { "s20026", "i15564", "i252437" }, feet = { "s20020", "i15564", "i252437" }, hands = { "i15564", "s20012", "i252437" }, head = { "i11646" }, legs = { "i11646", "i15564", "i252437" }, neck = { "s1249060", "s1249059", "s1249019" }, shield = { "s20017", "s13817", "s13689" }, shoulder = { "i18182", "i18172" }, twohand = { "s23800", "s1248760", "s13898" }, weapon = { "s23800", "s1248760", "s13898" }, wrist = { "s20011", "s1248665", "s7782" } },
  },
}
