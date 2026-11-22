-- SFX Manager - generates simple procedural sounds
-- No external dependencies, uses love.sound.newSoundData

local SFX = {}
SFX.__index = SFX

local function generateTone(frequency, duration, volume, waveType)
    local sampleRate = 44100
    local samples = math.floor(sampleRate * duration)
    local soundData = love.sound.newSoundData(samples, sampleRate, 16, 1)
    
    for i = 0, samples - 1 do
        local t = i / sampleRate
        local envelope = 1
        -- Quick attack, exponential decay
        if t < 0.01 then
            envelope = t / 0.01
        else
            envelope = math.exp(-(t - 0.01) * 8)
        end
        
        local value = 0
        if waveType == 'square' then
            value = math.sin(2 * math.pi * frequency * t) > 0 and 1 or -1
        elseif waveType == 'saw' then
            value = 2 * (frequency * t - math.floor(frequency * t + 0.5))
        elseif waveType == 'noise' then
            value = love.math.random() * 2 - 1
        else -- sine
            value = math.sin(2 * math.pi * frequency * t)
        end
        
        value = value * envelope * (volume or 0.3)
        soundData:setSample(i, value)
    end
    
    return love.audio.newSource(soundData, 'static')
end

local function generatePitchSequence(frequencies, durationPerNote, volume, waveType)
    local sampleRate = 44100
    local totalDuration = durationPerNote * #frequencies
    local samples = math.floor(sampleRate * totalDuration)
    local soundData = love.sound.newSoundData(samples, sampleRate, 16, 1)
    
    for i = 0, samples - 1 do
        local t = i / sampleRate
        local noteIndex = math.floor(t / durationPerNote) + 1
        if noteIndex > #frequencies then noteIndex = #frequencies end
        local noteT = (t - (noteIndex - 1) * durationPerNote) / durationPerNote
        local frequency = frequencies[noteIndex]
        
        local envelope = 1
        if noteT < 0.02 then
            envelope = noteT / 0.02
        else
            envelope = math.exp(-noteT * 10)
        end
        
        local value = math.sin(2 * math.pi * frequency * noteT * durationPerNote) * envelope * (volume or 0.2)
        soundData:setSample(i, value)
    end
    
    return love.audio.newSource(soundData, 'static')
end

function SFX.new()
    local self = setmetatable({}, SFX)
    
    -- Pre-generate all sounds
    self.sounds = {}
    
    -- Card draw - ascending pitch based on total value (we'll create variants)
    self.sounds.draw_card = {}
    for i = 1, 10 do
        local freq = 440 + i * 40 -- A4 + steps
        self.sounds.draw_card[i] = generateTone(freq, 0.15, 0.25, 'square')
    end
    -- Default draw card
    self.sounds.draw_card_default = generateTone(600, 0.15, 0.25, 'square')
    
    -- Bust - harsh noise
    self.sounds.bust = generateTone(100, 0.4, 0.4, 'noise')
    
    -- Attack/hit - short punch
    self.sounds.attack = generateTone(200, 0.1, 0.3, 'square')
    
    -- Perfect - ascending major chord
    self.sounds.perfect = generatePitchSequence({523.25, 659.25, 783.99}, 0.1, 0.3, 'sine') -- C5, E5, G5
    
    -- Enemy damage taken
    self.sounds.enemy_hit = generateTone(150, 0.12, 0.3, 'saw')
    
    -- Player damage taken
    self.sounds.player_hit = generateTone(120, 0.15, 0.35, 'saw')
    
    -- Button click
    self.sounds.click = generateTone(800, 0.05, 0.15, 'square')
    
    -- Coin gain
    self.sounds.coin = generatePitchSequence({880, 1100}, 0.05, 0.2, 'sine')
    
    -- Heal
    self.sounds.heal = generatePitchSequence({440, 554, 660}, 0.08, 0.25, 'sine')
    
    -- Card upgrade
    self.sounds.upgrade = generatePitchSequence({523, 784, 1046}, 0.08, 0.25, 'sine')
    
    -- Shop buy
    self.sounds.buy = generatePitchSequence({660, 880}, 0.06, 0.2, 'sine')
    
    -- Volume control
    self.volume = 1.0
    self.enabled = true
    
    return self
end

function SFX:setVolume(vol)
    self.volume = math.max(0, math.min(1, vol))
end

function SFX:setEnabled(enabled)
    self.enabled = enabled
end

function SFX:play(name, pitch)
    if not self.enabled then return end
    local sound = self.sounds[name]
    if not sound then return end
    
    local src = sound:clone()
    src:setVolume(self.volume)
    if pitch then src:setPitch(pitch) end
    src:play()
end

-- Play card draw with pitch based on total value (1-21)
function SFX:playDrawCard(totalValue)
    if not self.enabled then return end
    local idx = math.max(1, math.min(10, totalValue))
    local sound = self.sounds.draw_card[idx] or self.sounds.draw_card_default
    local src = sound:clone()
    src:setVolume(self.volume)
    src:play()
end

-- Play damage with pitch based on amount
function SFX:playDamage(amount)
    if not self.enabled then return end
    local pitch = 1.0 + math.min(amount / 50, 0.5)
    local sound = self.sounds.attack
    local src = sound:clone()
    src:setVolume(self.volume)
    src:setPitch(pitch)
    src:play()
end

return SFX