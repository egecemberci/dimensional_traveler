push      = require 'lib.push'
Gamestate = require 'lib.hump.gamestate'

-- ── Global constants ───────────────────────────────────────────────────────
-- These MUST be declared before any object/state files are required,
-- because those files read the constants at load time.

VIRTUAL_WIDTH  = 640
VIRTUAL_HEIGHT = 360
WINDOW_WIDTH   = 1280
WINDOW_HEIGHT  = 720

-- Ground: characters' feet land here
GROUND_Y = VIRTUAL_HEIGHT - math.floor(VIRTUAL_HEIGHT * 0.01)
SCALE_125 = 1.25

-- Character dimensions — edit these numbers directly to resize each character.
-- Canvas is 640 × 360, so a 96-wide sprite is about 1/7 of the screen.
PLAYER_W = math.floor(118 * SCALE_125)
PLAYER_H = math.floor(160 * SCALE_125)

ENEMY_W  = math.floor(96 * SCALE_125)
ENEMY_H  = math.floor(128 * SCALE_125)

ENEMY2_W = math.floor(80 * SCALE_125)
ENEMY2_H = math.floor(80 * SCALE_125)

BOSS_W   = math.floor(170 * SCALE_125)
BOSS_H   = math.floor(200 * SCALE_125)

BULLET_W = math.floor(36 * SCALE_125)
BULLET_H = math.floor(20 * SCALE_125)
-- ──────────────────────────────────────────────────────────────────────────

-- States and objects are required after the globals so their module-level
-- expressions (e.g. local SPEED = VIRTUAL_HEIGHT * 0.22) resolve correctly.
require 'states.Menu'
require 'states.Play'
require 'states.Pause'
require 'states.Win'
require 'states.GameOver'
require 'states.HighScore'
require 'objects.Player'
require 'objects.Bullet'
require 'objects.Enemy'
require 'objects.Enemy2'
require 'objects.Boss'

function love.load()
    love.graphics.setDefaultFilter('nearest', 'nearest')
    love.window.setTitle('The Dimensional Traveler')

    -- Font sizes derived from VIRTUAL_HEIGHT
    gFonts = {
        small  = love.graphics.newFont(math.floor(VIRTUAL_HEIGHT * 0.034)),  -- ~12 px
        medium = love.graphics.newFont(math.floor(VIRTUAL_HEIGHT * 0.061)),  -- ~22 px
        large  = love.graphics.newFont(math.floor(VIRTUAL_HEIGHT * 0.122)),  -- ~44 px
    }

    push:setupScreen(VIRTUAL_WIDTH, VIRTUAL_HEIGHT, WINDOW_WIDTH, WINDOW_HEIGHT, {
        fullscreen = false,
        resizable  = true,
        vsync      = true
    })

    Gamestate.switch(Menu)
end

function love.resize(w, h)
    push:resize(w, h)
end

function love.update(dt)
    Gamestate.update(dt)
end

function love.keypressed(key)
    Gamestate.keypressed(key)
end

function love.draw()
    push:start()
        Gamestate.draw()
    push:finish()
end
