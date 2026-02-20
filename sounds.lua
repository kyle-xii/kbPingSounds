---@class kbUIPingSounds
local addon = select(2, ...)

addon.sounds = {}
addon.allowedSoundIds = {}
addon.blockedSoundIds = {
  -- Common UI click from PlaySound(856).
  [856] = true, -- SOUNDKIT.IG_MAINMENU_OPTION_CHECKBOX_ON
  -- Mute social online alert (guild/friend member login notification).
  [567518] = true, -- sound/interface/friendjoin.ogg
  [2308363] = true, -- sound/interface/friendjoin.ogg.meta
  -- Mute profession/tradeskill recipe crafting sounds.
  [567404] = true, -- sound/interface/glyph_majorcreate.ogg
  [567425] = true, -- sound/interface/ui_reforging_reforge.ogg
  [567487] = true, -- sound/interface/glyph_minorcreate.ogg
  [567493] = true, -- sound/interface/jewelcraftingfinalize.ogg
  [642845] = true, -- sound/interface/ui_tradeskill_levelup_01.ogg
  [2173881] = true, -- sound/interface/ui_tradeskill_scrap.ogg
  [4642701] = true, -- sound/ui/ui_profession_spec_path_select_0_4642701.ogg
  [4642703] = true, -- sound/ui/ui_profession_spec_path_select_1_4642703.ogg
  -- Suppress repeated action-bar click sounds.
  [567407] = true, -- sound/interface/uchatscrollbutton.ogg
  [567437] = true, -- sound/interface/iuimainmenubuttona.ogg
  [567455] = true, -- sound/interface/magicclick.ogg
  [567481] = true, -- sound/interface/iuiinterfacebuttona.ogg
  [567524] = true, -- sound/interface/uspellicondrop.ogg
  [2308791] = true, -- sound/interface/uchatscrollbutton.ogg.meta
  [2308561] = true, -- sound/interface/iuimainmenubuttona.ogg.meta
  [2308603] = true, -- sound/interface/magicclick.ogg.meta
  [2308555] = true, -- sound/interface/iuiinterfacebuttona.ogg.meta
  [2308852] = true, -- sound/interface/uspellicondrop.ogg.meta
}
local traceCache = {}

local function addAllowedSound(soundId)
  local id = tonumber(soundId)
  if not id or addon.blockedSoundIds[id] or addon.allowedSoundIds[id] then
    return
  end
  addon.allowedSoundIds[id] = true
  table.insert(addon.sounds, id)
end

local function traceSound(kind, id, channel, extra)
  if not addon.db or not addon.db.trace then
    return
  end

  local key = kind..":"..tostring(id)..":"..tostring(channel)
  local now = GetTime()
  local last = traceCache[key]
  if last and (now - last) < 1 then
    return
  end
  traceCache[key] = now

  local msg = kind.." "..id.." channel="..tostring(channel)
  if extra then
    msg = msg.." "..extra
  end
  addon:AddonPrint(msg)
end

local basePingSounds = {
  ---------------
  --- PING SOUNDS
  ---------------
  5339002, -- standard ping
  --5339004, -- standard hostile variation, unused
  5340601, -- standard hostile
  5339006, -- assist
  5350036, -- attack
  5342387,
  5340605,

  ---------------
  --- BLIZZARD
  ---------------
  -- 567478,  -- Ready Check, also used by wow in the SFX channel by default
  -- 876098,  -- Blizzard Raid Emote

  ---------------
  --- DBM
  ---------------
  -- 543587,  -- Algalon: Beware!
  -- 552035,  -- BB Wolf: Run Away
  -- 552503,  -- Illidan: Not Prepared
  -- 1412178, -- Illidan: Not Prepared2
  -- 553193,  -- Kil'Jaeden: Destruction
  -- 554236,  -- Loatheb: I see you
  -- 566558,  -- Night Elf Bell
  -- 569200,  -- PvP Flag
  -- 546633,  -- C'Thun: You Will Die!
  -- 551703,  -- Headless Horseman: Laugh
  -- 553050,  -- Kaz'rogal: Marked
  -- 553566,  -- Lady Malande: Flee
  -- 555337,  -- Milhouse: Light You Up
  -- 563787,  -- Void Reaver: Marked
  -- 564859,  -- Yogg Saron: Laugh
}

for _, soundId in ipairs(basePingSounds) do
  addAllowedSound(soundId)
end

function addon:AddGeneratedSounds()
  for _, soundId in ipairs(addon.generatedUiDialogSounds or {}) do
    addAllowedSound(soundId)
  end
end

function addon:AddAddonSounds()
  if not addon.db.allowAddonMasterSounds then
    return
  end
  for sound, _ in pairs(addon.db.addonSounds or {}) do
    addAllowedSound(sound)
  end
end

--- Detect if an AddOn plays a blizzard soundfile through the 'Master' channel and unmute it
--- Furthermore add it to the addonSounds table to prevent it from being muted again
--- The sound won't instantly play, but it will play the next time it is triggered
function addon:HookPlaySoundFile()
  hooksecurefunc('PlaySoundFile', function(sound, channel)
    if not addon.db or not addon.db.addonSounds then return end
    local fileId = tonumber(sound)
    traceSound("PlaySoundFile", fileId or sound, channel)
    if channel ~= 'Master' or not fileId then return end
    if addon.blockedSoundIds[fileId] then
      ---@diagnostic disable-next-line: redundant-parameter
      MuteSoundFile(fileId)
      traceSound("BlockedFile", fileId, channel)
      return
    end
    if not addon.db.allowAddonMasterSounds then
      traceSound("IgnoredFile", fileId, channel, "master-learning-disabled")
      return
    end
    if addon.allowedSoundIds[fileId] or addon.db.addonSounds[fileId] then return end
    ---@diagnostic disable-next-line: redundant-parameter
    UnmuteSoundFile(fileId)
    addon.db.addonSounds[fileId] = true
    addAllowedSound(fileId)
    addon:AddonPrint('Soundfile '..fileId..' was played by an AddOn and will be unmuted on next play.')
  end)
end

function addon:HookPlaySound()
  hooksecurefunc('PlaySound', function(soundKitID, channel)
    local id = tonumber(soundKitID)
    if id then
      traceSound("PlaySound", id, channel)
      if addon.blockedSoundIds[id] then
        ---@diagnostic disable-next-line: redundant-parameter
        MuteSoundFile(id)
        traceSound("BlockedKit", id, channel)
      end
    end
  end)

  if C_Sound and C_Sound.PlaySound then
    hooksecurefunc(C_Sound, 'PlaySound', function(soundKitID, uiSoundSubType)
      local id = tonumber(soundKitID)
      if id then
        traceSound("C_Sound.PlaySound", id, uiSoundSubType)
      end
    end)
  end
end
