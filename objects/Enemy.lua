Enemy = {}
Enemy.__index = Enemy

local SCALE = 1.25
local SPEED, SIZE_SCALE = 28 * SCALE, 0.93
local VERT_SPEED, VERT_RANGE = 18 * SCALE, 36 * SCALE
local MOVE_MIN, MOVE_MAX = 0.8, 1.7
local SHOOT_LOCK, WALL_EPS = 0.18, 1.0
local SIGHTLINE_ACQUIRE_DELAY = 0.22
local COLLISION_RESUME_DELAY = 1.0
local COLLISION_PUSH_SPEED = 65 * SCALE
local COLLISION_DASH_SPEED, COLLISION_DASH_TIME = 260 * SCALE, 0.32

local JAB_TRIGGER_X = 54 * SCALE
local PRE_JAB_TIME = 0.34
local JAB_SPEED, JAB_TIME, JAB_DAMAGE = 820 * SCALE, 0.08, 1
local POST_JAB_WAIT = 0.08
local RETREAT_SPEED, RETREAT_TIME = 170 * SCALE, 0.45

local PRESSURE_WAIT = 1.0
local PRESSURE_BAND_INNER, PRESSURE_BAND_OUTER = 0, 55 * SCALE
local PRESSURE_RETREAT_SPEED = 42 * SCALE
local CAR_SPEED = 150 * SCALE

Enemy.instances = Enemy.instances or {}
Enemy.carEvent = Enemy.carEvent or nil

local function randInterval() return love.math.random() * (MOVE_MAX - MOVE_MIN) + MOVE_MIN end
local function clampEnemyX(e)
    local minX = e.minX or 0
    local maxX = e.maxX or (VIRTUAL_WIDTH - e.width)
    e.x = math.max(minX, math.min(maxX, e.x))
end

local function overlaps(a, b)
    return a.x < b.x + b.width and a.x + a.width > b.x and
           a.y < b.y + b.height and a.y + a.height > b.y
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

local function hasClearSightline(self, playerCenterX, selfCenterX)
    for _, other in ipairs(Enemy.instances) do
        if other ~= self and other.health > 0 then
            local ox = other.x + other.width * 0.5
            local betweenX = (ox - selfCenterX) * (ox - playerCenterX) < 0
            local laneOverlap = self.y < other.y + other.height and self.y + self.height > other.y
            if betweenX and laneOverlap then return false end
        end
    end
    return true
end

local function tickShooting(self, dt, bullets)
    if self.shootLockTimer > 0 then
        self.shootLockTimer = self.shootLockTimer - dt
        if self.shootLockTimer <= 0 then
            local dir = self.facingRight and 1 or -1
            local x = self.facingRight and (self.x + self.width) or self.x
            table.insert(bullets, Bullet.create(x, self.y + self.shootOffsetY, dir, 'biker'))
            self.fireTimer = 0
        end
        return
    end
    self.fireTimer = self.fireTimer + dt
    if self.fireTimer >= self.fireRate then self.shootLockTimer = SHOOT_LOCK end
end

local function resetCombatFire(self)
    self.fireTimer, self.shootLockTimer = 0, 0
end

local function inJabChain(self)
    return self.preJabTimer > 0 or self.jabTimer > 0 or self.postJabTimer > 0 or self.retreatTimer > 0
end

function Enemy.resetCarEvent()
    Enemy.carEvent = nil
end

function Enemy.startCarEvent(cameraX)
    if Enemy.carEvent and Enemy.carEvent.active then return end
    local img = love.graphics.newImage('assets/sprites/redneck/CarS.png')
    local scale = SCALE * 0.625
    local w, h = img:getWidth() * scale, img:getHeight() * scale
    Enemy.carEvent = {
        active = true,
        state = 'entering',
        img = img,
        scale = scale,
        x = cameraX + VIRTUAL_WIDTH + w,
        y = GROUND_Y - h + (75 * SCALE),
        width = w,
        height = h,
        hitboxXOffset = w * 0.1,
        hitboxYOffset = h * 0.45,
        hitboxWidth = w * 0.30,
        hitboxHeight = h * 0.25,
        damage = 10,
        hasHitPlayer = false,
        canDamagePlayer = false,
        stopTimer = 0.32,
        spawnedEnemies = false,
    }
end

function Enemy.updateCarEvent(dt, cameraX, enemies)
    local car = Enemy.carEvent
    if not car or not car.active then return end

    local frameLeft, frameRight = cameraX, cameraX + VIRTUAL_WIDTH

    if car.state == 'entering' then
        car.x = car.x - CAR_SPEED * dt
        if car.x + car.width <= frameRight + CAR_SPEED * 0.60 then
            car.x = frameRight - car.width + CAR_SPEED * 0.60
            car.state = 'stopped'
            if not car.spawnedEnemies then
                car.spawnedEnemies = true
                local count = love.math.random(2, 4)
                local pad = 12 * SCALE
                local frontStart = car.x + car.width + (ENEMY_W * SIZE_SCALE * 0.2) - 50
                local span = ENEMY_W * SIZE_SCALE * (count + 0.5)
                for i = 1, count do
                    local t = (i - 0.5) / count
                    local ex = frontStart + span * t + pad
                    local ey = GROUND_Y - ENEMY_H * SIZE_SCALE
                    local spawned = Enemy.create(ex, ey)
                    if enemies then table.insert(enemies, spawned) end
                end
                car.canDamagePlayer = true
            end
        end
    elseif car.state == 'stopped' then
        car.stopTimer = car.stopTimer - dt
        if car.stopTimer <= 0 then car.state = 'departing' end
    else
        car.x = car.x - CAR_SPEED * dt
        if car.x + car.width < frameLeft then
            car.active = false
        end
    end
end

function Enemy.getCarHitbox()
    local car = Enemy.carEvent
    if not car or not car.active or car.hasHitPlayer or (not car.canDamagePlayer) then return nil end
    return {
        x = car.x + car.hitboxXOffset,
        y = car.y + car.hitboxYOffset,
        w = car.hitboxWidth,
        h = car.hitboxHeight,
        damage = car.damage
    }
end

function Enemy.markCarHitPlayer()
    local car = Enemy.carEvent
    if car then car.hasHitPlayer = true end
end

function Enemy.drawCarEvent()
    local car = Enemy.carEvent
    if not car or not car.active then return end
    love.graphics.setColor(1, 1, 1, 1)
    love.graphics.draw(car.img, car.x, car.y, 0, car.scale, car.scale)
end

function Enemy.create(x, y)
    local self = setmetatable({}, Enemy)
    self.x, self.y = x, y
    self.width, self.height = ENEMY_W * SIZE_SCALE, ENEMY_H * SIZE_SCALE
    self.minX, self.maxX = 0, VIRTUAL_WIDTH - self.width
    self.hitboxWidth, self.hitboxHeight = self.width * 0.5, self.height * 0.88
    self.hitboxXOffset, self.hitboxYOffset = self.width * 0.22, self.height * 0.08
    self.health, self.speed = 3, SPEED

    self.fireTimer, self.fireRate, self.shootLockTimer = 0, 1.5, 0
    self.facingRight = false
    self.vxDir = love.math.random(0, 1) == 1 and 1 or -1
    self.vyDir = love.math.random(0, 1) == 1 and 1 or -1
    self.moveTimerX, self.moveTimerY = randInterval(), randInterval()

    self.preJabTimer, self.jabTimer, self.postJabTimer, self.retreatTimer = 0, 0, 0, 0
    self.jabDir, self.retreatDir, self.didJabHit = -1, 1, false
    self.pressureTimer = 0
    self.isPressureRetreating, self.inJabWarningRange = false, false
    self.hadClearSightline = false
    self.phaseWasActive, self.collisionResumeTimer = false, 0
    self.collisionDashTimer, self.collisionDashDir = 0, 0

    self.shootOffsetY = self.height * 0.14
    self.sprites = { idle = love.graphics.newImage('assets/sprites/redneck/BikerIdleS.png') }

    table.insert(Enemy.instances, self)
    return self
end

function Enemy:update(dt, player, bullets)
    local minY, maxY = GROUND_Y - self.height - VERT_RANGE, GROUND_Y - self.height
    local minX = (self.minX or 0)
    local maxX = (self.maxX or (VIRTUAL_WIDTH - self.width))
    local leftEdge = minX + WALL_EPS
    local rightEdge = maxX - WALL_EPS

    local selfCenterX = self.x + self.width * 0.5
    local playerCenterX = player.x + player.width * 0.5
    local playerDir = (playerCenterX >= selfCenterX) and 1 or -1
    local playerDistX = math.abs(playerCenterX - selfCenterX)
    local pressureInner = JAB_TRIGGER_X + PRESSURE_BAND_INNER
    local pressureOuter = JAB_TRIGGER_X + PRESSURE_BAND_OUTER
    local inPressureBand = playerDistX > pressureInner and playerDistX <= pressureOuter

    if not inJabChain(self) and playerDistX <= JAB_TRIGGER_X then
        self.preJabTimer, self.jabDir, self.didJabHit = PRE_JAB_TIME, playerDir, false
        self.pressureTimer, self.isPressureRetreating = 0, false
    end

    self.inJabWarningRange = inPressureBand and self.preJabTimer <= 0 and self.jabTimer <= 0 and self.postJabTimer <= 0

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
        if not self.didJabHit and overlaps(self, player) then
            player:takeDamage(JAB_DAMAGE)
            self.didJabHit = true
        end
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

        local clearSightline = hasClearSightline(self, playerCenterX, selfCenterX)
        if clearSightline and not self.hadClearSightline then
            self.fireTimer = math.max(self.fireTimer, self.fireRate - SIGHTLINE_ACQUIRE_DELAY)
        end
        self.hadClearSightline = clearSightline

        if self.isPressureRetreating then
            local awayDir = (playerCenterX >= selfCenterX) and -1 or 1
            self.facingRight = playerDir == 1
            local blockedByWall = (self.x <= leftEdge and awayDir < 0) or (self.x >= rightEdge and awayDir > 0)
            if not blockedByWall then self.x = self.x + awayDir * PRESSURE_RETREAT_SPEED * dt; clampEnemyX(self) end
            if clearSightline then tickShooting(self, dt, bullets) else resetCombatFire(self) end

        elseif clearSightline then
            self.facingRight = playerDir == 1
            tickShooting(self, dt, bullets)

        else
            resetCombatFire(self)
            self.moveTimerX, self.moveTimerY = self.moveTimerX - dt, self.moveTimerY - dt
            if self.moveTimerX <= 0 then self.vxDir, self.moveTimerX = -self.vxDir, randInterval() end
            if self.moveTimerY <= 0 then self.vyDir, self.moveTimerY = -self.vyDir, randInterval() end

            if self.x <= leftEdge and self.vxDir < 0 then self.vxDir, self.moveTimerX = 1, randInterval()
            elseif self.x >= rightEdge and self.vxDir > 0 then self.vxDir, self.moveTimerX = -1, randInterval() end

            self.x = self.x + self.vxDir * self.speed * dt
            self.y = self.y + self.vyDir * VERT_SPEED * dt
            clampEnemyX(self)

            if self.y < minY then self.y, self.vyDir = minY, 1
            elseif self.y > maxY then self.y, self.vyDir = maxY, -1 end

            self.facingRight = self.vxDir > 0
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
        for _, other in ipairs(Enemy.instances) do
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
        for _, other in ipairs(Enemy.instances) do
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

function Enemy:draw()
    local img = self.sprites.idle
    local sx, sy = self.width / img:getWidth(), self.height / img:getHeight()

    if self.preJabTimer > 0 then
        love.graphics.setColor(1.0, 0.62, 0.30, 1.0)
    elseif self.inJabWarningRange then
        love.graphics.setColor(1.0, 1.0, 0.20, 1.0)
    else
        love.graphics.setColor(1, 1, 1, 1)
    end

    if self.facingRight then
        love.graphics.draw(img, self.x + self.width, self.y, 0, -sx, sy)
    else
        love.graphics.draw(img, self.x, self.y, 0, sx, sy)
    end

    love.graphics.setColor(1, 1, 1, 1)
end

return Enemy
