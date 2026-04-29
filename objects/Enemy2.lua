Enemy2 = {}
Enemy2.__index = Enemy2

local SCALE = 1.25
local SIZE_SCALE = 1.4
local SPEED = 28 * SCALE
local SHOOT_LOCK, WALL_EPS = 2.0, 1.0
local VERT_SPEED, VERT_RANGE = 26 * SCALE, 42 * SCALE
local MOVE_MIN, MOVE_MAX = 0.55, 1.2
local COLLISION_RESUME_DELAY = 1.0
local COLLISION_PUSH_SPEED = 65 * SCALE
local COLLISION_DASH_SPEED, COLLISION_DASH_TIME = 260 * SCALE, 0.32

local JAB_TRIGGER_X = 54 * SCALE
local PRE_JAB_TIME = 0.34
local JAB_SPEED, JAB_TIME = 820 * SCALE, 0.08
local POST_JAB_WAIT = 0.08
local RETREAT_SPEED, RETREAT_TIME = 170 * SCALE, 0.45

local PRESSURE_WAIT = 1.0
local PRESSURE_BAND_INNER, PRESSURE_BAND_OUTER = 0, 55 * SCALE
local PRESSURE_RETREAT_SPEED = 42 * SCALE
local CLOSE_RANGE_NO_SHOOT = JAB_TRIGGER_X + PRESSURE_BAND_OUTER
local BACKSTEP_SPEED = SPEED * 2.0

Enemy2.instances = Enemy2.instances or {}

local function randInterval() return love.math.random() * (MOVE_MAX - MOVE_MIN) + MOVE_MIN end

local function clampEnemyX(e)
    local minX = e.minX or 0
    local maxX = e.maxX or (VIRTUAL_WIDTH - e.width)
    e.x = math.max(minX, math.min(maxX, e.x))
end

local function overlaps(a, b)
    return a.x < b.x + b.width and a.x + a.width > b.x and a.y < b.y + b.height and a.y + a.height > b.y
end

local function movementDirToward(other, playerCenterX)
    if other.collisionDashTimer and other.collisionDashTimer > 0 then return other.collisionDashDir or 0 end
    if other.jabTimer and other.jabTimer > 0 then return other.jabDir or 0 end
    if other.retreatTimer and other.retreatTimer > 0 then return other.retreatDir or 0 end
    if other.isPressureRetreating then
        local ox = other.x + other.width * 0.5
        return (playerCenterX >= ox) and -1 or 1
    end
    return other.vxDir or 0
end

local function anotherSkeletonPreparing(self)
    for _, other in ipairs(Enemy2.instances) do
        if other ~= self and other.health > 0 and (other.shootLockTimer or 0) > 0 then
            return true
        end
    end
    return false
end

local function tickShooting(self, dt, bullets)
    if self.shootLockTimer > 0 then
        self.shootLockTimer = self.shootLockTimer - dt
        if self.shootLockTimer <= 0 then
            local dir = self.facingRight and 1 or -1
            local x = self.facingRight and (self.x + self.width) or self.x
            table.insert(bullets, Bullet.create(x, self.y + self.shootOffsetY, dir, 'enemy2'))
            self.fireTimer = 0
        end
        return
    end
    self.fireTimer = self.fireTimer + dt
    if self.fireTimer >= self.fireRate and not anotherSkeletonPreparing(self) then
        self.shootLockTimer = SHOOT_LOCK
    end
end

local function resetCombatFire(self)
    self.fireTimer, self.shootLockTimer = 0, 0
end

local function inJabChain(self)
    return self.preJabTimer > 0 or self.jabTimer > 0 or self.postJabTimer > 0 or self.retreatTimer > 0
end

function Enemy2.create(x, y)
    local self = setmetatable({}, Enemy2)
    self.x, self.y = x, y
    self.width, self.height = ENEMY2_W * SIZE_SCALE, ENEMY2_H * SIZE_SCALE
    self.minX, self.maxX = 0, VIRTUAL_WIDTH - self.width
    self.hitboxWidth, self.hitboxHeight = self.width * 0.5, self.height * 0.88
    self.hitboxXOffset, self.hitboxYOffset = self.width * 0.22, self.height * 0.08
    self.health, self.speed = 3, SPEED

    self.fireTimer, self.fireRate, self.shootLockTimer = 0, 1.8 + love.math.random() * 1.2, 0
    self.fireTimer = love.math.random() * self.fireRate
    self.acquireLead = 0.08 + love.math.random() * 0.75
    self.facingRight = false
    self.vxDir = love.math.random(0, 1) == 1 and 1 or -1
    self.vyDir = love.math.random(0, 1) == 1 and 1 or -1
    self.moveTimerX, self.moveTimerY = randInterval(), randInterval()
    self.preJabTimer, self.jabTimer, self.postJabTimer, self.retreatTimer = 0, 0, 0, 0
    self.jabDir, self.retreatDir = -1, 1
    self.pressureTimer = 0
    self.isPressureRetreating = false
    self.hadClearSightline = false
    self.phaseWasActive, self.collisionResumeTimer = false, 0
    self.collisionDashTimer, self.collisionDashDir = 0, 0

    self.shootOffsetY = self.height * 0.14
    self.baseY = y
    self.sprites = {
        idle = love.graphics.newImage('assets/sprites/mob/SkeleIdleS.png'),
        shoot = love.graphics.newImage('assets/sprites/mob/SkeleShootS.png'),
    }
    self.deadSprite = love.graphics.newImage('assets/sprites/mob/SkeleDeadS.png')
    self.isEnemy2 = true

    table.insert(Enemy2.instances, self)
    return self
end

function Enemy2:update(dt, player, bullets)
    local minY, maxY = (self.baseY or self.y) - VERT_RANGE + 10, (self.baseY or self.y)
    local minX = self.minX or 0
    local maxX = self.maxX or (VIRTUAL_WIDTH - self.width)
    local leftEdge, rightEdge = minX + WALL_EPS, maxX - WALL_EPS

    local selfCenterX = self.x + self.width * 0.5
    local playerCenterX = player.x + player.width * 0.5
    local playerDir = (playerCenterX >= selfCenterX) and 1 or -1
    local playerDistX = math.abs(playerCenterX - selfCenterX)
    local pressureInner = JAB_TRIGGER_X + PRESSURE_BAND_INNER
    local pressureOuter = JAB_TRIGGER_X + PRESSURE_BAND_OUTER
    local inPressureBand = playerDistX > pressureInner and playerDistX <= pressureOuter

    if not inJabChain(self) and playerDistX <= JAB_TRIGGER_X then
        self.preJabTimer, self.jabDir = PRE_JAB_TIME, playerDir
        self.pressureTimer, self.isPressureRetreating = 0, false
    end

    if self.preJabTimer > 0 then
        self.preJabTimer = self.preJabTimer - dt
        resetCombatFire(self)
        self.facingRight = self.jabDir == 1
        if self.preJabTimer <= 0 then self.jabTimer = JAB_TIME end

    elseif self.jabTimer > 0 then
        self.jabTimer = self.jabTimer - dt
        resetCombatFire(self)
        self.facingRight = self.jabDir == 1
        self.x = self.x + self.jabDir * JAB_SPEED * dt
        clampEnemyX(self)
        if self.jabTimer <= 0 then self.postJabTimer = POST_JAB_WAIT end

    elseif self.postJabTimer > 0 then
        self.postJabTimer = self.postJabTimer - dt
        resetCombatFire(self)
        if self.postJabTimer <= 0 then
            self.retreatDir = (self.x <= leftEdge) and 1 or ((self.x >= rightEdge) and -1 or self.jabDir)
            self.retreatTimer = RETREAT_TIME
        end

    elseif self.retreatTimer > 0 then
        self.retreatTimer = self.retreatTimer - dt
        resetCombatFire(self)
        local dir = self.retreatDir
        if self.x <= leftEdge and dir < 0 then dir = 1; self.retreatDir = 1
        elseif self.x >= rightEdge and dir > 0 then dir = -1; self.retreatDir = -1 end
        self.facingRight = dir == 1
        self.x = self.x + dir * RETREAT_SPEED * dt
        clampEnemyX(self)

    else
        if inPressureBand then
            self.pressureTimer = self.pressureTimer + dt
            if self.pressureTimer >= PRESSURE_WAIT then self.isPressureRetreating = true end
        else
            self.pressureTimer, self.isPressureRetreating = 0, false
        end

        if not self.hadClearSightline then
            self.fireTimer = math.max(self.fireTimer, self.fireRate - self.acquireLead)
        end
        self.hadClearSightline = true

        self.moveTimerX, self.moveTimerY = self.moveTimerX - dt, self.moveTimerY - dt
        if self.moveTimerX <= 0 then self.vxDir, self.moveTimerX = -self.vxDir, randInterval() end
        if self.moveTimerY <= 0 then self.vyDir, self.moveTimerY = -self.vyDir, randInterval() end

        if self.x <= leftEdge and self.vxDir < 0 then self.vxDir, self.moveTimerX = 1, randInterval()
        elseif self.x >= rightEdge and self.vxDir > 0 then self.vxDir, self.moveTimerX = -1, randInterval() end

        if self.isPressureRetreating then
            local awayDir = (playerCenterX >= selfCenterX) and -1 or 1
            self.facingRight = playerDir == 1
            local blockedByWall = (self.x <= leftEdge and awayDir < 0) or (self.x >= rightEdge and awayDir > 0)
            if not blockedByWall then self.x = self.x + awayDir * BACKSTEP_SPEED * dt; clampEnemyX(self) end
            self.y = self.y + self.vyDir * (VERT_SPEED * 0.75) * dt
            if self.y < minY then self.y, self.vyDir = minY, 1
            elseif self.y > maxY then self.y, self.vyDir = maxY, -1 end
            if playerDistX > CLOSE_RANGE_NO_SHOOT then tickShooting(self, dt, bullets) else resetCombatFire(self) end
        else
            self.facingRight = playerDir == 1
            self.x = self.x + self.vxDir * (self.speed * 1.05) * dt
            self.y = self.y + self.vyDir * VERT_SPEED * dt
            clampEnemyX(self)
            if self.y < minY then self.y, self.vyDir = minY, 1
            elseif self.y > maxY then self.y, self.vyDir = maxY, -1 end
            tickShooting(self, dt, bullets)
        end
    end

    local phaseActive = inJabChain(self) or inPressureBand or self.isPressureRetreating
    if phaseActive then
        self.phaseWasActive = true
        self.collisionResumeTimer = 0
    elseif self.phaseWasActive then
        self.phaseWasActive = false
        self.collisionResumeTimer = COLLISION_RESUME_DELAY
    elseif self.collisionResumeTimer > 0 then
        self.collisionResumeTimer = math.max(0, self.collisionResumeTimer - dt)
    end

    local nearLeftWall = self.x <= leftEdge
    local nearRightWall = self.x >= rightEdge
    if self.collisionDashTimer <= 0 then
        for _, other in ipairs(Enemy2.instances) do
            if other ~= self and other.health > 0 and overlaps(self, other) then
                local otherDir = movementDirToward(other, playerCenterX)
                local otherMovingToward = (otherDir > 0 and other.x < self.x) or (otherDir < 0 and other.x > self.x)
                if (nearLeftWall or nearRightWall) and otherMovingToward then
                    self.collisionDashDir = nearLeftWall and 1 or -1
                    self.collisionDashTimer = COLLISION_DASH_TIME
                    self.facingRight = self.collisionDashDir > 0
                    break
                end
            end
        end
    end

    if self.collisionDashTimer > 0 then
        self.collisionDashTimer = self.collisionDashTimer - dt
        self.x = self.x + self.collisionDashDir * COLLISION_DASH_SPEED * dt
        clampEnemyX(self)
    elseif (not phaseActive) and self.collisionResumeTimer <= 0 then
        for _, other in ipairs(Enemy2.instances) do
            if other ~= self and other.health > 0 and overlaps(self, other) then
                local dir = (self.x + self.width * 0.5 <= other.x + other.width * 0.5) and -1 or 1
                self.x = self.x + dir * COLLISION_PUSH_SPEED * dt
                clampEnemyX(self)
                if self.x <= leftEdge and dir < 0 then self.vxDir = 1
                elseif self.x >= rightEdge and dir > 0 then self.vxDir = -1 end
                break
            end
        end
    end
end

function Enemy2:draw()
    local img = (self.shootLockTimer > 0) and self.sprites.shoot or self.sprites.idle
    local sx, sy = self.width / img:getWidth(), self.height / img:getHeight()
    love.graphics.setColor(1, 1, 1, 1)

    if self.facingRight then
        love.graphics.draw(img, self.x + self.width, self.y, 0, -sx, sy)
    else
        love.graphics.draw(img, self.x, self.y, 0, sx, sy)
    end

    love.graphics.setColor(1, 1, 1, 1)
end

return Enemy2
