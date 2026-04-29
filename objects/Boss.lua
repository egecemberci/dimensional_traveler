Boss = {}
Boss.__index = Boss

local SCALE = 1.25
local SIZE_SCALE = 0.84
local PREPARE_TIME = 0.42
local FIRE_RATE = 1.35
local BULLET_SPEED = 235 * SCALE
local MIN_DIAG_X = 0.24

local HOVER_X_SPEED = 55 * SCALE
local HOVER_Y_SPEED = 34 * SCALE
local DIST_KEEP = 170 * SCALE

local PRE_JAB_TIME = 2.0
local JAB_DOWN_SPEED = 780 * SCALE
local JAB_RISE_SPEED = 210 * SCALE
local GROUND_HOLD_TIME = 6.0
local POST_JAB_NO_SHOOT = 2.0
local JAB_HIT_DAMAGE = 5

function Boss.create(x, y)
    local self = setmetatable({}, Boss)
    self.x, self.y = x, y
    self.width, self.height = BOSS_W * SIZE_SCALE, BOSS_H * SIZE_SCALE
    self.maxHealth, self.health = 50, 50

    self.facingRight = false
    self.fireRate, self.fireTimer = FIRE_RATE, love.math.random() * FIRE_RATE
    self.isPreparing, self.prepareTimer = false, 0

    self.state = 'hover'
    self.jabTelegraphTimer = 0
    self.groundedWaitTimer = 0
    self.postJabNoShootTimer = 0
    self.didJabHitPlayer = false
    self.arenaMinX = VIRTUAL_WIDTH * 0.08
    self.arenaMaxX = VIRTUAL_WIDTH - self.width - VIRTUAL_WIDTH * 0.08
    self.arenaTopY = VIRTUAL_HEIGHT * 0.05
    self.arenaBottomY = VIRTUAL_HEIGHT * 0.35

    self.shootOffsetX = self.width * 0.5
    self.shootOffsetY = self.height * 0.20

    self.sprites = {
        idle = love.graphics.newImage('assets/sprites/mob/GhastIdleS.png'),
        shoot = love.graphics.newImage('assets/sprites/mob/GhastShootS.png'),
        dead = love.graphics.newImage('assets/sprites/mob/GhastDeadS.png'),
    }
    self.deadSprite = self.sprites.dead
    self.isBoss = true
    return self
end

local function clamp(v, lo, hi)
    if v < lo then return lo end
    if v > hi then return hi end
    return v
end

local function rectsOverlap(ax, ay, aw, ah, bx, by, bw, bh)
    return ax < bx + bw and ax + aw > bx and ay < by + bh and ay + ah > by
end

function Boss:shootAtPlayer(player, bullets)
    local bx = self.x + self.shootOffsetX
    local by = self.y + self.shootOffsetY
    local px = player.x + player.width * 0.5
    local py = player.y + player.height * 0.4

    local dx = px - bx
    local dy = math.max(16, py - by)
    local len = math.sqrt(dx * dx + dy * dy)
    if len < 0.001 then return end

    local nx, ny = dx / len, dy / len
    if math.abs(nx) < MIN_DIAG_X then
        nx = (nx >= 0) and MIN_DIAG_X or -MIN_DIAG_X
        local y2 = 1 - nx * nx
        ny = (y2 > 0) and math.sqrt(y2) or 0.92
    end

    local b = Bullet.create(bx, by, nx >= 0 and 1 or -1, 'boss')
    b.dx = nx * BULLET_SPEED
    b.dy = math.abs(ny) * BULLET_SPEED
    table.insert(bullets, b)
end

function Boss:updateShooting(dt, player, bullets)
    if self.postJabNoShootTimer > 0 then
        self.postJabNoShootTimer = self.postJabNoShootTimer - dt
        self.isPreparing, self.prepareTimer = false, 0
        return
    end
    if self.state == 'pre_jab' or self.state == 'jab_down' then
        self.isPreparing, self.prepareTimer = false, 0
        return
    end

    self.facingRight = (player.x + player.width * 0.5) > (self.x + self.width * 0.5)

    if self.isPreparing then
        self.prepareTimer = self.prepareTimer - dt
        if self.prepareTimer <= 0 then
            self.isPreparing = false
            self:shootAtPlayer(player, bullets)
            self.fireTimer = 0
        end
        return
    end

    self.fireTimer = self.fireTimer + dt
    if self.fireTimer >= self.fireRate then
        self.isPreparing = true
        self.prepareTimer = PREPARE_TIME
    end
end

function Boss:updateHover(dt, player)
    local px = player.x + player.width * 0.5
    local sx = self.x + self.width * 0.5
    self.x = self.x + (self.facingRight and 1 or -1) * (HOVER_X_SPEED * 0.2) * dt

    local hoverTargetY = clamp(player.y - self.height * 1.35, self.arenaTopY, self.arenaBottomY)
    if self.y < hoverTargetY then self.y = math.min(hoverTargetY, self.y + HOVER_Y_SPEED * dt)
    else self.y = math.max(hoverTargetY, self.y - HOVER_Y_SPEED * dt) end

    self.x = clamp(self.x, self.arenaMinX, self.arenaMaxX)
    self.y = clamp(self.y, self.arenaTopY, self.arenaBottomY)
end

function Boss:update(dt, player, bullets)
    self.facingRight = (player.x + player.width * 0.5) > (self.x + self.width * 0.5)
    self:updateShooting(dt, player, bullets)

    local hb = self:getHitbox()
    local phx = player.x + (player.hitboxXOffset or 0)
    local phw = player.currentHitboxWidth or player.width
    local playerXAligned = (phx < hb.x + hb.w) and (phx + phw > hb.x)

    if self.state == 'hover' then
        self:updateHover(dt, player)
        if playerXAligned then
            self.state = 'pre_jab'
            self.jabTelegraphTimer = PRE_JAB_TIME
            self.didJabHitPlayer = false
            self.isPreparing, self.prepareTimer = false, 0
        end

    elseif self.state == 'pre_jab' then
        self.jabTelegraphTimer = self.jabTelegraphTimer - dt
        if self.jabTelegraphTimer <= 0 then
            self.state = 'jab_down'
        end

    elseif self.state == 'jab_down' then
        self.y = self.y + JAB_DOWN_SPEED * dt
        local spriteTouchingGround = (self.y + self.height) >= GROUND_Y
        if spriteTouchingGround then
            self.y = math.min(self.y, GROUND_Y - self.height)
            self.state = 'grounded_wait'
            self.groundedWaitTimer = GROUND_HOLD_TIME
        end

    elseif self.state == 'grounded_wait' then
        self.groundedWaitTimer = self.groundedWaitTimer - dt
        if self.groundedWaitTimer <= 0 then self.state = 'jab_rise' end

    else -- jab_rise
        local riseTarget = clamp(player.y - self.height * 1.25, self.arenaTopY, self.arenaBottomY)
        self.y = self.y - JAB_RISE_SPEED * dt
        if self.y <= riseTarget then
            self.y = riseTarget
            self.state = 'hover'
            self.postJabNoShootTimer = POST_JAB_NO_SHOOT
        end
    end

    if (self.state == 'jab_down' or self.state == 'grounded_wait') and (not self.didJabHitPlayer) then
        local hb = self:getHitbox()
        local px = player.x + (player.hitboxXOffset or 0)
        local py = player.y + (player.hitboxYOffset or 0)
        local pw = player.currentHitboxWidth or player.width
        local ph = player.currentHitboxHeight or player.height
        if rectsOverlap(hb.x, hb.y, hb.w, hb.h, px, py, pw, ph) then
            player:takeDamage(JAB_HIT_DAMAGE)
            self.didJabHitPlayer = true
        end
    end

    self.x = clamp(self.x, self.arenaMinX, self.arenaMaxX)
    self.y = clamp(self.y, self.arenaTopY, GROUND_Y - self.height)
end

function Boss:getHitbox()
    return {
        x = self.x + self.width * 0.15,
        y = self.y + self.height * 0.10,
        w = self.width * 0.65,
        h = self.height * 0.55,
    }
end

function Boss:draw()
    local img = (self.isPreparing or self.state == 'pre_jab') and self.sprites.shoot or self.sprites.idle
    local sx, sy = self.width / img:getWidth(), self.height / img:getHeight()
    love.graphics.setColor(1, 1, 1, 1)
    if self.facingRight then
        love.graphics.draw(img, self.x + self.width, self.y, 0, -sx, sy)
    else
        love.graphics.draw(img, self.x, self.y, 0, sx, sy)
    end
    love.graphics.setColor(1, 1, 1, 1)
end

function Boss:drawHUD()
    local barW = VIRTUAL_WIDTH * 0.25
    local barX = VIRTUAL_WIDTH / 2 - barW / 2
    local barY = VIRTUAL_HEIGHT * 0.025
    local barH = VIRTUAL_HEIGHT * 0.018
    local panelPad = 4
    local panelCol = {0.18, 0.13, 0.09, 0.86}
    local parchment = {0.96, 0.92, 0.76, 1}
    love.graphics.setColor(panelCol)
    love.graphics.rectangle('fill', barX - panelPad, barY - panelPad, barW + panelPad * 2, barH + panelPad * 2, 3, 3)
    love.graphics.setColor(0.18, 0.08, 0.22)
    love.graphics.rectangle('fill', barX, barY, barW, barH)
    love.graphics.setColor(0.62, 0.30, 0.86)
    love.graphics.rectangle('fill', barX, barY, barW * (self.health / self.maxHealth), barH)
    love.graphics.setColor(parchment)
    love.graphics.setFont(gFonts.small)
    love.graphics.printf('Ghast', 0, barY - 1, VIRTUAL_WIDTH, 'center')
end

return Boss
