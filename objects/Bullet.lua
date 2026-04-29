Bullet = {}
Bullet.__index = Bullet

local SCALE = 1.25
local BASE_SPEED, BIKER_SPEED = 244 * SCALE, 200 * SCALE
local GHAST_BULLET_SPEED_MULT = 0.62
local ENEMY2_VISUAL_SCALE = 1.75
local BIKER_H_MULT = 1.15
local BIKER_HITBOX_W_MULT, BIKER_HITBOX_H_MULT = 0.5, 0.35
local BIKER_HITBOX_X_MULT, BIKER_HITBOX_Y_MULT = 0.06, 0.275

local function applyBikerHitbox(self)
    self.hitboxWidth = self.width * BIKER_HITBOX_W_MULT
    self.hitboxHeight = self.height * BIKER_HITBOX_H_MULT
    self.hitboxXOffset = self.width * BIKER_HITBOX_X_MULT
    self.hitboxYOffset = self.height * BIKER_HITBOX_Y_MULT
end

local function setBulletType(self, source, dir)
    self.dx, self.damage = BASE_SPEED * dir, 1
    if source == 'biker' then
        self.dx, self.damage = BIKER_SPEED * dir, 3
        self.height = BULLET_H * BIKER_H_MULT
        self.sprite = love.graphics.newImage('assets/sprites/redneck/BikerBulletS.png')
        applyBikerHitbox(self)
    elseif source == 'player' then
        self.sprite = love.graphics.newImage('assets/sprites/player/PlayerBulletS.png')
    elseif source == 'enemy2' then
        self.dx = BASE_SPEED * dir
        self.damage = 5
        self.sprite = love.graphics.newImage('assets/sprites/mob/SkeleBullet.png')
        local visualW = self.width * ENEMY2_VISUAL_SCALE
        local visualH = self.height * ENEMY2_VISUAL_SCALE
        self.hitboxWidth = visualW * 0.60
        self.hitboxHeight = visualH * 0.30
        self.hitboxXOffset = 0
        self.hitboxYOffset = visualH * 0.30
    elseif source == 'boss' then
        self.dx = BASE_SPEED * GHAST_BULLET_SPEED_MULT * dir
        self.damage = 10
        self.width = self.width * 1.05
        self.height = self.height * 1.2
        self.sprite = love.graphics.newImage('assets/sprites/mob/GhastBulletS.png')
        self.hitboxWidth = self.width * 1.0
        self.hitboxHeight = self.height * 0.90
        self.hitboxXOffset = self.width * 0.05
        self.hitboxYOffset = self.height * 0.12
    else
        self.sprite = love.graphics.newImage('assets/sprites/mob/SkeleBullet.png')
    end
end

function Bullet.create(x, y, dir, source)
    local self = setmetatable({}, Bullet)
    self.x, self.y = x, y
    self.dx, self.dy = 0, 0
    self.width, self.height = BULLET_W, BULLET_H
    self.dead, self.killTimer = false, nil
    self.source, self.dir = source or 'player', dir or 1
    setBulletType(self, self.source, self.dir)
    return self
end

function Bullet:startDelayedKill(delay)
    if self.killTimer == nil then self.killTimer = delay or 0 end
end

function Bullet:update(dt)
    if self.dead then return end
    self.x, self.y = self.x + self.dx * dt, self.y + self.dy * dt

    if self.killTimer then
        self.killTimer = self.killTimer - dt
        if self.killTimer <= 0 then self.dead = true; return end
    end

    local maxX = (MAX_WORLD_X or VIRTUAL_WIDTH) + self.width * 2
    if self.x < -self.width * 2 or self.x > maxX or self.y < -self.height * 2 or self.y > VIRTUAL_HEIGHT + self.height * 2 then
        self.dead = true
    end
end

function Bullet:draw()
    if self.dead then return end

    local img = self.sprite
    local sx, sy = self.width / img:getWidth(), self.height / img:getHeight()
    if self.source == 'enemy2' then
        sx, sy = sx * ENEMY2_VISUAL_SCALE, sy * ENEMY2_VISUAL_SCALE
    end
    love.graphics.setColor(1, 1, 1)
    if self.source == 'player' and self.dir < 0 then
        love.graphics.draw(img, self.x + self.width, self.y, 0, -sx, sy)
    elseif self.source == 'biker' and self.dir > 0 then
        love.graphics.draw(img, self.x + self.width, self.y, 0, -sx, sy)
    elseif self.source == 'enemy2' and self.dir > 0 then
        love.graphics.draw(img, self.x + self.width, self.y, 0, -sx, sy)
    else
        love.graphics.draw(img, self.x, self.y, 0, sx, sy)
    end

end

return Bullet
