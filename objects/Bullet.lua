Bullet = {}
Bullet.__index = Bullet

-- SPRITE PATHS
--   Player bullet: assets/sprites/player/PlayerBulletS.png
--   Enemy bullet:  assets/sprites/mob/SkeleBullet.png
--   Enemy2 bullet: assets/sprites/mob/GhastBulletS.png
--   Boss bullet:   assets/sprites/redneck/BikerBulletS.png

-- Bullet speed scales with VIRTUAL_WIDTH so crossing the screen
-- takes the same amount of time at any resolution.
local BULLET_SPEED = VIRTUAL_WIDTH * 0.38   -- pixels/sec (slow enough to dodge)

function Bullet.create(x, y, dir, source)
    local self = setmetatable({}, Bullet)
    self.x      = x
    self.y      = y
    self.dx     = BULLET_SPEED * dir
    self.dy     = 0
    self.width  = BULLET_W
    self.height = BULLET_H
    self.dead   = false
    self.source = source or 'player'

    if self.source == 'player' then
        self.sprite = love.graphics.newImage('assets/sprites/player/PlayerBulletS.png')
    elseif self.source == 'enemy2' then
        self.sprite = love.graphics.newImage('assets/sprites/mob/GhastBulletS.png')
    elseif self.source == 'boss' then
        self.sprite = love.graphics.newImage('assets/sprites/redneck/BikerBulletS.png')
    else
        self.sprite = love.graphics.newImage('assets/sprites/mob/SkeleBullet.png')
    end
    return self
end

function Bullet:update(dt)
    self.x = self.x + self.dx * dt
    self.y = self.y + self.dy * dt
    if self.x < 0 or self.x > VIRTUAL_WIDTH or
       self.y < 0 or self.y > VIRTUAL_HEIGHT then
        self.dead = true
    end
end

function Bullet:draw()
    local img = self.sprite
    local sx  = self.width  / img:getWidth()
    local sy  = self.height / img:getHeight()
    love.graphics.setColor(1, 1, 1)
    love.graphics.draw(img, self.x, self.y, 0, sx, sy)
end

return Bullet
