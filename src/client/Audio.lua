-- Every sound in the game. All ids are free sounds from Roblox's own library, looked up on Roblox's
-- public toolbox API (apis.roblox.com/toolbox-service) from the licensed uploaders "Roblox",
-- "APMOfficial" and "ProSoundEffects". Nobody has listened to them yet: they were picked by name and
-- length, so swap any that sound wrong.
--
--   music1    9040596849       Carousel (album "Fairground - Zoo")         APMOfficial  151 s
--   music2    1838895004       Funfair (album "Barrel Organ")              APMOfficial  144 s
--   music3    1838796580       Carnival (album "Carrousel")                APMOfficial  118 s
--   (the first pick, 1842071889 Whimsical Carousel, sounded like a fantasy adventure game: Mac, 2026-12-22)
--   coin      9117246569       Pay Phone Dropping Quarters Into Coin Slot 5 ProSoundEffects
--   crank     9118047781       Ratchet Wrench Gear Winding 3               ProSoundEffects
--   rattle    9117268552       Pebbles Movement 3                          ProSoundEffects
--   thunk     9117582906       Plastic Impacts Dish Shaped Planter 4       ProSoundEffects
--   pop       9113263649       Balloon Pop 3                               ProSoundEffects
--   horn      9117240797       Party Horn 6                                ProSoundEffects
--   horn2     9117241274       Party Horn 12                               ProSoundEffects
--   bell      9114058992       Desk Bell Rings 7                           ProSoundEffects
--   cheer     9113137529       Applause Nightclub 1                        ProSoundEffects
--   fanfare   1844584698       Winner                                      APMOfficial  5 s
--   drumroll  1840444182       Drum Rolls (A)                              APMOfficial  8 s
--   fireworks 9114447104       Fireworks Fast 2                            ProSoundEffects
--   stamp     9114026047       Date Stamp Big Office Impact Good Squeak 2  ProSoundEffects
--   chime     9116394545       Magic Glows Soft Clusters Of Chiming Hits 1 ProSoundEffects
--   register  9113728625       Cash Register 1                             ProSoundEffects
--   coins     127645268874265  CoinTransfer_01                             Roblox
--   click     15675032796      Roblox_UI_Small_Click                       Roblox
--   whoosh    15675024286      Roblox_UI_Whoosh_01                         Roblox
--   squeak1-5 9125994570 9125994553 9125994773 9118742154 9119536579  squeeze toys   ProSoundEffects
local SoundService = game:GetService("SoundService")

local Audio = {}

local IDS = {
	music1 = 9040596849,
	music2 = 1838895004,
	music3 = 1838796580,
	coin = 9117246569,
	crank = 9118047781,
	rattle = 9117268552,
	thunk = 9117582906,
	pop = 9113263649,
	horn = 9117240797,
	horn2 = 9117241274,
	bell = 9114058992,
	cheer = 9113137529,
	fanfare = 1844584698,
	drumroll = 1840444182,
	fireworks = 9114447104,
	jingle = 9113849492, -- Coins Or Keys Jingle 6 (ProSoundEffects, 1 s): Coins from your shelf (Mac asked for a coin jingle)
	spray = 9119522956, -- Spray Paint 4 (ProSoundEffects, 1 s): painting your tent (it played the capsule's balloon pop; Mac: "sounds wrong")
	sparkle = 9126073001, -- Synth Sparkle Tone High Pitch Bell Tone Ding (ProSoundEffects, 1 s): picking a squishy's colour in the Dex
	fire = 9114446277, -- Fire Whoosh 6 (ProSoundEffects, 2 s): squeezing a dragon
	-- the crowd that reacts when someone shows off a new squishy (Mac: "a audible golf clap and ooh/haha and
	-- groupies screaming when you get the legendary chase"); all ProSoundEffects, picked by name, unheard
	clap = 9113137529, -- Applause Nightclub 1 (6 s), played quietly as a polite clap
	ooh = 9114360647, -- Excited Foreign Crowd 5 (4 s)
	haha = 9114011965, -- Crowd Laugh Reverberant Interior 4 (4 s)
	applause = 1839316147, -- Applause (APMOfficial, 6 s)
	whoops = 9114015257, -- Crowd Whoops And Screams 1 (4 s)
	screams = 9114013719, -- Crowd Scream 1 (7 s)
	zap = 9114277757, -- Electric Zaps 12 (ProSoundEffects, 1 s): squishing a Legendary
	-- the tent pad's present (Mac: "make it original not like the sounds we have already because it cheapens
	-- the other moments"); used nowhere else, picked by name, unheard
	slide = 9119198150, -- Slide Whistle 6 (ProSoundEffects, 1 s): the present falling
	knock = 9114756156, -- Hammer Nail Into Wood 9 (ProSoundEffects, 1 s): it lands and rattles
	glock = 1842312835, -- Glockenspiel Sounds (a) (APMOfficial, 5 s): it bursts open
	stamp = 9114026047,
	chime = 9116394545,
	register = 9113728625,
	coins = 127645268874265,
	click = 15675032796,
	whoosh = 15675024286,
	squeak1 = 9125994570,
	squeak2 = 9125994553,
	squeak3 = 9125994773,
	squeak4 = 9118742154,
	squeak5 = 9119536579,
}
-- squeaks were at the default 0.7 (Mac: "The intro squish noise is loud turn it down")
local VOLUME = { squeak1 = 0.3, squeak2 = 0.3, squeak3 = 0.3, squeak4 = 0.3, squeak5 = 0.3, music1 = 0.2, music2 = 0.2, music3 = 0.2, cheer = 0.5, drumroll = 0.6, fireworks = 0.5, zap = 0.35, sparkle = 0.45, fire = 0.5, spray = 0.5, jingle = 0.4, click = 0.4, whoosh = 0.4, coins = 0.5, register = 0.45, slide = 0.5, knock = 0.5, glock = 0.55 }

local folder = Instance.new("Folder")
folder.Name = "SquishyAudio"
folder.Parent = SoundService
local sounds = {}

local function get(name)
	local s = sounds[name]
	if not s and IDS[name] then
		s = Instance.new("Sound")
		s.Name = name
		s.SoundId = "rbxassetid://" .. tostring(IDS[name])
		s.Volume = VOLUME[name] or 0.7
		s.Parent = folder
		sounds[name] = s
	end
	return s
end

-- Never errors: a missing sound is just silence.
function Audio.play(name, pitch, volume)
	local s = get(name)
	if not s then
		return nil
	end
	pcall(function()
		s.PlaybackSpeed = pitch or 1
		if volume then
			s.Volume = volume
		end
		s.TimePosition = 0
		s:Play()
	end)
	return s
end

function Audio.stop(name)
	local s = sounds[name]
	if s then
		pcall(function()
			s:Stop()
		end)
	end
end

-- rarity adds a second sound on top of the squeak, richer each step up, so you can hear how good it is
-- (Mac: "a squishy sound and flair should depend on rarity too").
local RARITY_LAYER = { nil, { "pop", 1.5, 0.2 }, { "chime", 1, 0.3 }, { "bell", 1.2, 0.35 }, { "fanfare", 1.15, 0.3 }, { "fanfare", 1.3, 0.3 } }
function Audio.squeak(info, pitchScale, rarity)
	Audio.play("squeak" .. tostring(info and info.squeak or 1), (info and info.pitch or 1) * (pitchScale or 1))
	local layer = rarity and RARITY_LAYER[rarity]
	if layer then
		Audio.play(layer[1], layer[2], layer[3])
	end
end

-- The crowd's reaction to a squishy being shown off. Common gets none, so the plaza is not noisy all the time.
function Audio.crowd(rarity, chase)
	if chase then
		Audio.play("screams", 1, 0.6)
		Audio.play("whoops", 1, 0.5)
	elseif rarity == 2 then
		Audio.play("clap", 1, 0.2)
	elseif rarity == 3 then
		Audio.play("ooh", 1, 0.4)
	elseif rarity == 4 then
		Audio.play("ooh", 1, 0.4)
		Audio.play("haha", 1, 0.35)
		Audio.play("applause", 1, 0.4)
	elseif rarity >= 5 then
		Audio.play("whoops", 1, 0.55)
		Audio.play("applause", 1, 0.5)
	end
end

-- Three fairground tunes, one after another, round and round.
function Audio.startMusic()
	local order = { "music1", "music2", "music3" }
	local i = 0
	local function nextTrack()
		i = i % #order + 1
		local s = get(order[i])
		pcall(function()
			s.TimePosition = 0
			s:Play()
		end)
	end
	for _, name in order do
		get(name).Ended:Connect(nextTrack)
	end
	nextTrack()
end

-- Load the opening's sounds ahead of time so the first capsule is not silent.
function Audio.preload()
	for _, name in { "coin", "crank", "rattle", "thunk", "pop", "horn", "bell", "cheer", "chime", "stamp" } do
		get(name)
	end
end

return Audio
