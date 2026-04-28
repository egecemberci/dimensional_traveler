Boss = {}
Boss.__index = Boss

-- Boss: Biker
-- SPRITE PATHS (assets/sprites/redneck/)
--   Normal / Phase-1: BikerIdleS.png   (tinted red in phase 2)
--   Bullet:           BikerBulletS.png

-- Spread shot vertical drift, scales with VIRTUAL_HEIGHT
local SPREAD_DY = VIRTUAL_HEIGHT * 0.20

function Boss.create(x, y)
    local self = setmetatable({}, Boss)
    self.x         = x
    self.y         = y
    self.width     = BOSS_W
    self.height    = BOSS_H
    self.maxHealth = 10
    self.health    = 10
    self.phase     = 1
    -- Speed and fire-rate scale with resolution
    self.speed     = VIRTUAL_HEIGHT * 0.06   -- phase-1 patrol speed (slow and menacing)
    self.fireRate  = 5    -- seconds between shots phase 1; raise to shoot less often
    self.fireTimer = 0
    self.moveDir   = -1

    self.sprite = love.graphics.newImage('assets/sprites/redneck/BikerIdleS.png')
    return self
end

function Boss:update(dt, player, bullets)
    -- Transition to phase 2 at 50 % health
    if self.health <= self.maxHealth / 2 and self.phase == 1 then
        self.phase    = 2
        self.speed    = VIRTUAL_HEIGHT * 0.14   -- noticeably faster in phase 2
        self.fireRate = 2.5   -- seconds between shots phase 2; raise to shoot less often
    end

    -- Patrol the right half of the screen
    self.x = self.x + self.speed * self.moveDir * dt
    if self.x < VIRTUAL_WIDTH / 2 then
        self.x = VIRTUAL_WIDTH / 2; self.moveDir = 1
    end
    if self.x > VIRTUAL_WIDTH - self.width - 5 then
        self.x = VIRTUAL_WIDTH - self.width - 5; self.moveDir = -1
    end

    -- Back away if player gets too close
    local closeThreshold = VIRTUAL_WIDTH * 0.10
    if math.abs(player.x - self.x) < closeThreshold then
        self.moveDir = player.x < self.x and 1 or -1
    end

    -- Shoot toward player
    self.fireTimer = self.fireTimer + dt
    if self.fireTimer >= self.fireRate then
        self.fireTimer = 0
        local dir = player.x < self.x and -1 or 1
        local bx  = self.x + self.width / 2
        local by  = self.y + self.height / 2
        if self.phase == 1 then
            table.insert(bullets, Bullet.create(bx, by, dir, 'boss'))
        else
            -- Three-way spread
            local straight = Bullet.create(bx, by, dir, 'boss')
            local up       = Bullet.create(bx, by, dir, 'boss')
            local down     = Bullet.create(bx, by, dir, 'boss')
            up.dy   = -SPREAD_DY
            down.dy =  SPREAD_DY
            table.insert(bullets, straight)
            table.insert(bullets, up)
            table.insert(bullets, down)
        end
    end
end

function Boss:draw()
    local sx = self.width  / self.sprite:getWidth()
    local sy = self.height / self.sprite:getHeight()
    -- Tint red in phase 2 to signal enraged state
    love.graphics.setColor(self.phase == 2 and {1, 0.3, 0.3} or {1, 1, 1})
    love.graphics.draw(self.sprite, self.x, self.y, 0, sx, sy)
    love.graphics.setColor(1, 1, 1)

    -- Boss health bar (top-center of virtual canvas)
    local barW = VIRTUAL_WIDTH * 0.25
    local barX = VIRTUAL_WIDTH / 2 - barW / 2
    local barY = VIRTUAL_HEIGHT * 0.025
    local barH = VIRTUAL_HEIGHT * 0.018
    love.graphics.setColor(0.3, 0, 0)
    love.graphics.rectangle('fill', barX, barY, barW, barH)
    love.graphics.setColor(0.9, 0.1, 0.1)
    love.graphics.rectangle('fill', barX, barY, barW * (self.health / self.maxHealth), barH)
    love.graphics.setColor(1, 1, 1)
    love.graphics.setFont(gFonts.small)
    love.graphics.printf('BOSS', 0, barY - 1, VIRTUAL_WIDTH, 'center')
end

return Boss
