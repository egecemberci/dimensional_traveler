Player = {}
Player.__index = Player

local SCALE = 1.25
local SPEED, GRAVITY = 119 * SCALE, 650 * SCALE
local JUMP_FORCE = -400 * SCALE
local MAX_JUMP_RISE, FORCED_FALL_DY = 115 * SCALE, 10 * SCALE
local CROUCH_SPEED_MULT, JUMP_SPRITE_LIFT = 0.35, 8

local SHOOT_STAGE1_TIME, SHOOT_STAGE2_TIME = 0.35, 0.15
local SHOOT_RECOVER_TIME, SHOOT_COOLDOWN = 0.15, 0.50
local SIGIL_STAGE2_TAIL = 0.1
local DEATH1_TIME, DEATH2_TIME, DEATH3_TIME = 0.55, 0.65, 0.75
local RESPAWN_AIR_OFFSET = 220 * SCALE
local MAX_HEALTH = 25

local function clamp(v, lo, hi) return math.max(lo, math.min(hi, v)) end
local function down(a, b) return love.keyboard.isDown(a) or love.keyboard.isDown(b) end

local function setHitbox(self, w, h, x, y)
    self.currentHitboxWidth, self.currentHitboxHeight = self.width * w, self.height * h
    self.hitboxXOffset, self.hitboxYOffset = self.width * x, self.height * y
end

function Player.create(x, y)
    local self = setmetatable({}, Player)
    self.x, self.y = x, y
    self.width, self.height = PLAYER_W, PLAYER_H
    self.dy, self.onGround, self.jumpStartY = 0, false, nil

    self.maxHealthLevel = MAX_HEALTH
    self.healthLevel, self.lives, self.score = self.maxHealthLevel, 3, 0
    self.startX, self.startY = x, y
    self.minX, self.maxX = 0, VIRTUAL_WIDTH - self.width

    self.isCrouching, self.isRunning, self.facingRight = false, false, true
    self.currentHitboxWidth, self.currentHitboxHeight = self.width, self.height
    self.hitboxXOffset, self.hitboxYOffset = 0, 0

    self.sprites = {
        idle = love.graphics.newImage('assets/sprites/player/PlayerIdleS.png'),
        run = love.graphics.newImage('assets/sprites/player/PlayerRunS.png'),
        jump = love.graphics.newImage('assets/sprites/player/PlayerJumpS.png'),
        crouch = love.graphics.newImage('assets/sprites/player/PlayerCrouchS.png'),
        cheer = love.graphics.newImage('assets/sprites/player/PlayerCheerS.png'),
        shoot1 = love.graphics.newImage('assets/sprites/player/PlayerShoot1S.png'),
        shoot2 = love.graphics.newImage('assets/sprites/player/PlayerShoot2S.png'),
        sigil = love.graphics.newImage('assets/sprites/player/PlayerSigilS.png'),
        dead1 = love.graphics.newImage('assets/sprites/player/PlayerDead1S.png'),
        dead2 = love.graphics.newImage('assets/sprites/player/PlayerDead2S.png'),
        dead3 = love.graphics.newImage('assets/sprites/player/PlayerDead3S.png'),
    }

    self.currentSprite = self.sprites.idle
    self.shootState, self.shootStateTimer = 'idle', 0
    self.shootCooldownTimer, self.pendingShot = 0, false
    self.requiresHoldForStage1 = false
    self.isDying, self.deathStage, self.deathTimer = false, 0, 0
    self.respawnFalling = false
    self.forceCheer = false
    return self
end

function Player:isStandingStillForShoot()
    return (not self.forceCheer) and (not self.isDying) and (not self.respawnFalling) and self.onGround and not self.isCrouching and not down('a', 'left') and not down('d', 'right')
end

function Player:tryStartShot()
    if self.shootState ~= 'idle' or self.shootCooldownTimer > 0 or not self:isStandingStillForShoot() then return false end
    self.shootState, self.shootStateTimer, self.requiresHoldForStage1 = 'charge1', SHOOT_STAGE1_TIME, true
    return true
end

function Player:consumeShotRequest()
    local fired = self.pendingShot
    self.pendingShot = false
    return fired
end

function Player:update(dt)
    local inputLocked = self.inputLocked == true

    if self.forceCheer then
        self.isCrouching, self.isRunning = false, false
        self.pendingShot, self.requiresHoldForStage1 = false, false
        self.shootState, self.shootStateTimer = 'idle', 0
        self.currentSprite = self.sprites.cheer
        self.dy = 0
        self.onGround = true
        return
    end

    self.dy = self.dy + GRAVITY * dt
    self.y = self.y + self.dy * dt

    if self.jumpStartY and self.dy < 0 then
        local capY = self.jumpStartY - MAX_JUMP_RISE
        if self.y <= capY then self.y, self.dy = capY, FORCED_FALL_DY end
    end

    if self.y + self.height >= GROUND_Y then
        self.y, self.dy, self.onGround, self.jumpStartY = GROUND_Y - self.height, 0, true, nil
    else
        self.onGround = false
    end

    if self.isDying then
        self.isCrouching, self.isRunning = false, false
        self.pendingShot, self.requiresHoldForStage1 = false, false
        self.shootState, self.shootStateTimer = 'idle', 0
        self.deathTimer = self.deathTimer - dt
        if self.deathTimer <= 0 then
            if self.deathStage == 1 then
                self.deathStage, self.deathTimer = 2, DEATH2_TIME
            elseif self.deathStage == 2 then
                self.deathStage, self.deathTimer = 3, DEATH3_TIME
            else
                if self.lives <= 0 then
                    Gamestate.switch(GameOver, self.score)
                    return
                end
                self.isDying, self.deathStage, self.deathTimer = false, 0, 0
                self.respawnFalling = true
                self.healthLevel = self.maxHealthLevel
                self.x, self.y = self.startX, self.startY - RESPAWN_AIR_OFFSET
                self.dy = 0
                self.onGround = false
            end
        end
        local s = self.sprites
        self.currentSprite = (self.deathStage == 1 and s.dead1) or (self.deathStage == 2 and s.dead2) or s.dead3
        return
    end

    if self.respawnFalling then
        self.isCrouching, self.isRunning = false, false
        self.pendingShot, self.requiresHoldForStage1 = false, false
        self.shootState, self.shootStateTimer = 'idle', 0
        self.currentSprite = self.sprites.jump
        if self.onGround then self.respawnFalling = false end
        return
    end

    local left = (not inputLocked) and down('a', 'left')
    local right = (not inputLocked) and down('d', 'right')
    self.isCrouching = (not inputLocked) and self.onGround and down('s', 'down')
    self.isRunning = self.onGround and not self.isCrouching and (left or right)

    local moveSpeed = self.isCrouching and (SPEED * CROUCH_SPEED_MULT) or SPEED
    if left then self.x, self.facingRight = self.x - moveSpeed * dt, false
    elseif right then self.x, self.facingRight = self.x + moveSpeed * dt, true end
    self.x = clamp(self.x, self.minX, self.maxX)

    if self.isCrouching then setHitbox(self, 0.45, 0.52, 0.30, 0.44)
    elseif not self.onGround then setHitbox(self, 0.40, 0.53, 0.30, 0.12)
    elseif self.isRunning then setHitbox(self, 0.34, 0.76, 0.33, 0.18)
    else setHitbox(self, 0.30, 0.80, 0.35, 0.15) end

    self.shootCooldownTimer = math.max(0, self.shootCooldownTimer - dt)

    if self.shootState ~= 'idle' then
        if self.shootState == 'charge1' and self.requiresHoldForStage1 and ((not love.keyboard.isDown('space')) or inputLocked) then
            self.shootState, self.shootStateTimer, self.requiresHoldForStage1, self.pendingShot = 'idle', 0, false, false
        else
            self.shootStateTimer = self.shootStateTimer - dt
            if self.shootState == 'charge1' and self.shootStateTimer <= 0 then
                self.shootState, self.shootStateTimer = 'charge2', SHOOT_STAGE2_TIME
                self.pendingShot, self.shootCooldownTimer, self.requiresHoldForStage1 = true, SHOOT_COOLDOWN, false
            elseif self.shootState == 'charge2' and self.shootStateTimer <= 0 then
                self.shootState, self.shootStateTimer = 'recover', SHOOT_RECOVER_TIME
            elseif self.shootState == 'recover' and self.shootStateTimer <= 0 then
                self.shootState = 'idle'
            end
        end
    end

    local s = self.sprites
    if self.shootState == 'charge1' then self.currentSprite = s.shoot1
    elseif self.shootState == 'charge2' then self.currentSprite = s.shoot2
    elseif self.shootState == 'recover' and not self.isRunning and self.onGround and not self.isCrouching then self.currentSprite = s.shoot2
    elseif self.isCrouching then self.currentSprite = s.crouch
    elseif not self.onGround then self.currentSprite = s.jump
    elseif self.isRunning then self.currentSprite = s.run
    else self.currentSprite = s.idle end
end

function Player:jump()
    if self.onGround then self.dy, self.jumpStartY = JUMP_FORCE, self.y end
end

function Player:takeDamage(damage)
    if self.isDying or self.respawnFalling then return end
    self.healthLevel = self.healthLevel - (damage or 1)
    if self.healthLevel > 0 then return end
    self.lives = self.lives - 1
    self.healthLevel = 0
    self.isDying, self.deathStage, self.deathTimer = true, 1, DEATH1_TIME
    self.isCrouching, self.isRunning = false, false
    self.pendingShot, self.requiresHoldForStage1 = false, false
    self.shootState, self.shootStateTimer = 'idle', 0
    self.dy = 0
end

function Player:draw()
    local img = self.currentSprite
    local sx, sy = self.width / img:getWidth(), self.height / img:getHeight()
    local drawY = (img == self.sprites.jump) and (self.y - JUMP_SPRITE_LIFT) or self.y

    love.graphics.setColor(1, 1, 1)
    if self.facingRight then
        love.graphics.draw(img, self.x, drawY, 0, sx, sy)
    else
        love.graphics.draw(img, self.x + self.width, drawY, 0, -sx, sy)
    end

    local showSigil = self.shootState == 'charge1' or
        (self.shootState == 'charge2' and self.shootStateTimer > (SHOOT_STAGE2_TIME - SIGIL_STAGE2_TAIL))
    if showSigil then
        local s = self.sprites.sigil
        local w, h = self.width * 0.32, self.height * 0.32
        local sigilX = self.facingRight and (self.x + self.width * 0.50) or (self.x + self.width * 0.18)
        love.graphics.draw(s, sigilX, self.y - self.height * 0.08, 0, w / s:getWidth(), h / s:getHeight())
    end

end

return Player
