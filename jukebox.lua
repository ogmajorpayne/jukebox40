local http = require("http")
local fs = require("filesystem")
local audio = require("audio")
local math = require("math")
math.randomseed(os.time())

-- GitHub raw URLs
local playlist_url = "https://raw.githubusercontent.com/ogmajorpayne/bmajors-cc.tweaked-music-jukebox/main/playlist.txt"
local base_url = "https://raw.githubusercontent.com/ogmajorpayne/bmajors-cc.tweaked-music-jukebox/main/"

local converted_songs = {}
local play_queue = {}
local current_index = 1

-- Check if a value exists in a table
local function table_contains(tbl, val)
    for _, v in ipairs(tbl) do
        if v == val then return true end
    end
    return false
end

-- Fetch playlist from GitHub
local function fetch_playlist()
    local response = http.get(playlist_url)
    if not response then
        print("Failed to fetch playlist from GitHub")
        return {}
    end
    local songs = {}
    for line in response:readAll():gmatch("[^\r\n]+") do
        if line:match("%.mp3$") then
            table.insert(songs, line)
        end
    end
    response:close()
    return songs
end

-- Download and convert MP3 to DFPWM
local function download_convert(song)
    local mp3_path = "/disk/" .. song
    local dfpwm_path = mp3_path:gsub("%.mp3$", ".dfpwm")
    if not fs.exists(dfpwm_path) then
        local content = http.get(base_url .. song)
        if content then
            local f = io.open(mp3_path, "wb")
            f:write(content:readAll())
            f:close()
            content:close()
            audio.convertMP3toDFPWM(mp3_path, dfpwm_path)
            os.remove(mp3_path)
        else
            print("Failed to download: " .. song)
            return nil
        end
    end
    converted_songs[song] = dfpwm_path
    return dfpwm_path
end

-- Shuffle a table
local function shuffle(t)
    for i = #t, 2, -1 do
        local j = math.random(i)
        t[i], t[j] = t[j], t[i]
    end
end

-- Update play queue with only new songs
local function update_queue()
    local playlist = fetch_playlist()
    local new_songs = {}
    for _, song in ipairs(playlist) do
        if not converted_songs[song] then
            if download_convert(song) then
                table.insert(new_songs, song)
            end
        elseif not table_contains(play_queue, song) then
            table.insert(new_songs, song)
        end
    end
    shuffle(new_songs)
    for _, song in ipairs(new_songs) do
        table.insert(play_queue, song)
    end
end

-- Initial queue update
update_queue()

-- Main loop
while true do
    if #play_queue == 0 then
        os.sleep(5)
        update_queue()
    else
        local song = play_queue[current_index]
        local dfpwm_file = converted_songs[song]
        if dfpwm_file and fs.exists(dfpwm_file) then
            audio.play(dfpwm_file)
            while audio.isPlaying(dfpwm_file) do
                os.sleep(0.5)
            end
        else
            print("Skipping missing file: " .. tostring(song))
        end

        current_index = current_index + 1
        if current_index > #play_queue then
            current_index = 1
            update_queue()
        end
    end
end
