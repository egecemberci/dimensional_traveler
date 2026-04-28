Enemy2 = {}
Enemy2.__index = Enemy2

-- Level 2 enemy: Ghast (floating unit, cave theme)
-- SPRITE PATHS (assets/sprites/mob/)
--   Idle:   GhastIdleS.png
--   Shoot:  GhastShootS.png

local SPEED = VIRTUAL_HEIGHT * 0.07   -- slow floating patrol

function Enemy2.create(x, y)
    local self = setmetatable({}, Enemy2)
    self.x      = x
    self.y      = y
    self.width  = ENEMY2_W
    self.height = ENEMY2_H
    self.health = 3
    self.speed  = SPEED

    self.moveDir     = -1
    self.patrolTimer = 0
    self.patrolTime  = 3

    self.fireTimer = 0
    self.fireRate  = 4    -- seconds between shots; raise to make enemy shoot less often

    self.shootDisplayTimer = 0
    self.shootRange        = VIRTUAL_WIDTH * 0.40

    -- ── SHOOT HEIGHT ──────────────────────────────────────────────────────
    -- The bullet spawns at  self.y + self.shootOffsetY.
    -- 0 = top of sprite,  self.height = bottom of sprite.
    -- Change the multiplier below to line up the shot with the mouth/hand in your sprite.
    self.shootOffsetY = self.height * 0.50   -- ← adjust this to set bullet spawn height
    -- ──────────────────────────────────────────────────────────────────────

    self.sprites = {
        idle  = love.graphics.newImage('assets/sprites/mob/GhastIdleS.png'),
        shoot = love.graphics.newImage('assets/sprites/mob/GhastShootS.png'),
    }
    return self
end

function Enemy2:update(dt, player, bullets)
    -- Patrol (floats; no gravity)
    self.patrolTimer = self.patrolTimer + dt
    if self.patrolTimer >= self.patrolTime then
        self.moveDir     = -self.moveDir
        self.patrolTimer = 0
    end
    self.x = self.x + self.speed * self.moveDir * dt

    if self.x < 0 then
        self.x = 0; self.moveDir = 1
    end
    if self.x > VIRTUAL_WIDTH - self.width then
        self.x = VIRTUAL_WIDTH - self.width; self.moveDir = -1
    end

    -- Shoot at player when within range
    self.shootDisplayTimer = math.max(0, self.shootDisplayTimer - dt)
    if math.abs(player.x - self.x) < self.shootRange then
        self.fireTimer = self.fireTimer + dt
        if self.fireTimer >= self.fireRate then
            self.fireTimer         = 0
            self.shootDisplayTimer = 0.3
            local dir = player.x > self.x and 1 or -1
            table.insert(bullets, Bullet.create(
                self.x + self.width / 2,
                self.y + self.shootOffsetY,   -- height controlled by shootOffsetY above
                dir, 'enemy2'
            ))
        end
    end
end

function Enemy2:draw()
    local img = self.shootDisplayTimer > 0 and self.sprites.shoot or self.sprites.idle
    local sx  = self.width  / img:getWidth()
    local sy  = self.height / img:getHeight()
    love.graphics.setColor(1, 1, 1)
    love.graphics.draw(img, self.x, self.y, 0, sx, sy)
end

return Enemy2
