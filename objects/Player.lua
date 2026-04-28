Player = {}
Player.__index = Player

-- SPRITE PATHS (assets/sprites/player/)
--   Idle:   PlayerIdleS.png
--   Run:    PlayerRunS.png
--   Jump:   PlayerJumpS.png
--   Crouch: PlayerCrouchS.png
--   Shoot:  PlayerShoot1S.png

-- Speed and physics scale with VIRTUAL_HEIGHT so they feel the same
-- regardless of what resolution is set in main.lua.
local SPEED      = VIRTUAL_HEIGHT * 0.22   -- pixels/sec horizontal (slow, weighty retro feel)
local GRAVITY    = VIRTUAL_HEIGHT * 0.70   -- pixels/sec² downward pull
local JUMP_FORCE = -(VIRTUAL_HEIGHT * 0.60) -- pixels/sec upward burst

function Player.create(x, y)
    local self = setmetatable({}, Player)
    self.x      = x
    self.y      = y
    -- Width/height come from the globals defined in main.lua
    self.width  = PLAYER_W
    self.height = PLAYER_H
    self.dy     = 0
    self.onGround   = false
    self.healthLevel = 5
    self.lives       = 3
    self.score       = 0
    self.startX      = x
    self.startY      = y
    self.isCrouching         = false
    self.currentHitboxHeight = self.height
    self.facingRight = true

    self.sprites = {
        idle   = love.graphics.newImage('assets/sprites/player/PlayerIdleS.png'),
        run    = love.graphics.newImage('assets/sprites/player/PlayerRunS.png'),
        jump   = love.graphics.newImage('assets/sprites/player/PlayerJumpS.png'),
        crouch = love.graphics.newImage('assets/sprites/player/PlayerCrouchS.png'),
        shoot  = love.graphics.newImage('assets/sprites/player/PlayerShoot1S.png'),
    }
    self.currentSprite = self.sprites.idle
    self.shootTimer    = 0
    return self
end

function Player:update(dt)
    -- Gravity
    self.dy = self.dy + GRAVITY * dt
    self.y  = self.y  + self.dy   * dt

    -- Land on ground
    if self.y + self.height >= GROUND_Y then
        self.y        = GROUND_Y - self.height
        self.dy       = 0
        self.onGround = true
    else
        self.onGround = false
    end

    -- Horizontal movement
    if love.keyboard.isDown('a') or love.keyboard.isDown('left') then
        self.x           = self.x - SPEED * dt
        self.facingRight = false
    elseif love.keyboard.isDown('d') or love.keyboard.isDown('right') then
        self.x           = self.x + SPEED * dt
        self.facingRight = true
    end
    self.x = math.max(0, math.min(VIRTUAL_WIDTH - self.width, self.x))

    -- Crouch (ground only) — hitbox shrinks to half height
    if self.onGround and (love.keyboard.isDown('s') or love.keyboard.isDown('down')) then
        self.isCrouching         = true
        self.currentHitboxHeight = self.height / 2
    else
        self.isCrouching         = false
        self.currentHitboxHeight = self.height
    end

    if self.shootTimer > 0 then
        self.shootTimer = self.shootTimer - dt
    end

    -- Pick active sprite
    if self.shootTimer > 0 then
        self.currentSprite = self.sprites.shoot
    elseif self.isCrouching then
        self.currentSprite = self.sprites.crouch
    elseif not self.onGround then
        self.currentSprite = self.sprites.jump
    elseif love.keyboard.isDown('a') or love.keyboard.isDown('d') or
           love.keyboard.isDown('left') or love.keyboard.isDown('right') then
        self.currentSprite = self.sprites.run
    else
        self.currentSprite = self.sprites.idle
    end
end

function Player:jump()
    if self.onGround then
        self.dy = JUMP_FORCE
    end
end

function Player:takeDamage()
    self.healthLevel = self.healthLevel - 1
    if self.healthLevel <= 0 then
        self.lives = self.lives - 1
        if self.lives > 0 then
            self.x, self.y   = self.startX, self.startY
            self.dy          = 0
            self.healthLevel = 5
        else
            Gamestate.switch(GameOver, self.score)
        end
    end
end

function Player:draw()
    local img = self.currentSprite
    local sx  = self.width  / img:getWidth()
    local sy  = self.height / img:getHeight()
    love.graphics.setColor(1, 1, 1)
    if self.facingRight then
        love.graphics.draw(img, self.x, self.y, 0, sx, sy)
    else
        love.graphics.draw(img, self.x + self.width, self.y, 0, -sx, sy)
    end
end

return Player
