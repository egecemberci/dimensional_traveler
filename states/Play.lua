Play = {}
local LEVEL1_WIDTH = 2200
local CAMERA_EASE_SPEED = 3.8
local LEVEL_END_TRIGGER_FROM_CAMERA_MAX = 20
local LEVEL_END_IDLE_TIME = 1.0
local LEVEL_END_CHEER_TIME = 2.5
local LEVEL_END_FADE_TIME = 1.2
local LEVEL_START_FADE_IN_TIME = 1.0
local BOSS_WIN_WAIT = 5.0
local BOSS_WIN_FADE_TIME = 1.2
local LEVEL2_ENC1_TRIGGER = 50
local LEVEL2_TO_ENC2 = 200
local LEVEL2_TO_BOSS = 400
local function onScreenX(x, w, cameraX) return x + w > cameraX and x < cameraX + VIRTUAL_WIDTH end
local function carOnScreen(cameraX)
    local car = Enemy.carEvent
    return car and car.active and (not car.spawnedEnemies) and (car.x + car.width > cameraX) and (car.x < cameraX + VIRTUAL_WIDTH)
end
local function updateSkyScale(play)
    if not play.bgLayers or not play.bgLayers[1] then return end
    local sky = play.bgLayers[1]
    local maxCam = math.max(0, play.levelWidth - VIRTUAL_WIDTH)
    local minScaledW = VIRTUAL_WIDTH + maxCam * sky.speed
    local baseScale = VIRTUAL_HEIGHT / sky.img:getHeight()
    sky.scale = math.max(baseScale, minScaledW / sky.img:getWidth())
    sky.scaleX, sky.scaleY = nil, nil
end
local function spawnBikersRight(enemies, cameraX, count, gap)
    for i = 1, count do
        local e = Enemy.create(cameraX + VIRTUAL_WIDTH + 30 + (i - 1) * (gap or 90), GROUND_Y - ENEMY_H)
        table.insert(enemies, e)
    end
end
local function spawnBikerLeft(enemies, cameraX)
    local e = Enemy.create(cameraX - ENEMY_W - 30, GROUND_Y - ENEMY_H)
    e.vxDir, e.facingRight = 1, true
    table.insert(enemies, e)
end
local function spawnSkeletonsRight(enemies, cameraX, count, gap)
    for i = 1, count do
        local e = Enemy2.create(cameraX + VIRTUAL_WIDTH + 30 + (i - 1) * (gap or 85), GROUND_Y - ENEMY2_H * 1.5)
        e.forceEnterDir, e.forceEnterSpeedMult = -1, 7.0
        table.insert(enemies, e)
    end
end
local function spawnSkeletonLeft(enemies, cameraX)
    local e = Enemy2.create(cameraX - ENEMY2_W - 30, GROUND_Y - ENEMY2_H * 1.55)
    e.forceEnterDir, e.forceEnterSpeedMult, e.facingRight = 1, 6.0, true
    table.insert(enemies, e)
end
local function spawnLeftWarningShot(bullets, cameraX, source, y)
    local bx = cameraX - BULLET_W * 2
    table.insert(bullets, Bullet.create(bx, y, 1, source))
end
function Play:enter(level, prevScore, prevLives)
    self.level    = level    or 1
    self.levelWidth = VIRTUAL_WIDTH
    self.bgScroll = 0
    self.cameraX  = 0
    self.cameraTargetX = 0

    self.player       = Player.create(VIRTUAL_WIDTH * 0.06, GROUND_Y - PLAYER_H)
    self.player.score = prevScore or 0
    self.player.lives = prevLives or 3

    self.bullets = {}
    self.corpses = {}
    self.boss    = nil
    self.enemy2DeadSprite = nil
    self.combatLockCameraX = nil
    self.levelEndTriggered = false
    self.levelEndTimer = 0
    self.levelFadeAlpha = 0
    self.levelIntroFadeAlpha = (self.level == 2) and 1 or 0
    self.levelEndPhase = nil
    self.bossDefeatTimer = nil
    self.bossDefeatPhase = nil
    self.bossDefeatPhaseTimer = 0
    self.showHitboxes = false

    if self.level == 1 then
        self.levelWidth = LEVEL1_WIDTH
        Enemy.instances = {}
        Enemy.resetCarEvent()
        self.enemies = {}
        self.bikerDeadSprite = love.graphics.newImage('assets/sprites/redneck/BikerDeadS.png')
        self.bgLayers = {
            { img = love.graphics.newImage('assets/sprites/forest/chiliad most sea.png'), speed = 0.01, y = -20, nonLoop = true },
            { img = love.graphics.newImage('assets/sprites/forest/TreesGood.png'),        speed = 0.25, y = -90 },
            { img = love.graphics.newImage('assets/sprites/forest/Ground2.png'),          speed = 0.6, y = 185 },
        }
        updateSkyScale(self)
        self.progressX = 0
        self.timeline = {
            phase = 1,
            firstClearX = nil,
            secondClearX = nil,
            thirdTriggerX = nil,
            finalClearX = nil,
            flankWarned = false,
        }
        self.levelEndX = LEVEL1_WIDTH - VIRTUAL_WIDTH - LEVEL_END_TRIGGER_FROM_CAMERA_MAX
    else
        Enemy2.instances = {}
        self.enemy2DeadSprite = love.graphics.newImage('assets/sprites/mob/SkeleDeadS.png')
        self.enemies = {}
        self.boss = nil
        self.levelWidth = math.floor(LEVEL2_ENC1_TRIGGER + LEVEL2_TO_ENC2 + LEVEL2_TO_BOSS + VIRTUAL_WIDTH * 4)

        local bgImg     = love.graphics.newImage('assets/sprites/cave/Cave1.png')
        local midImg    = love.graphics.newImage('assets/sprites/cave/CaveFrameFix.png')
        local groundImg = love.graphics.newImage('assets/sprites/cave/CaveGroundFix.png')
        local bgScale = (VIRTUAL_HEIGHT / bgImg:getHeight()) * 1.18
        local frameScale = VIRTUAL_HEIGHT / midImg:getHeight()
        self.bgLayers = {
            { img = bgImg,     speed = 0.2, nonLoop = true, y = 0,   scale  = bgScale },
            { img = midImg,    speed = 0.90, nonLoop = true, y = 0,   scale  = frameScale },
            { img = groundImg, speed = 1.25,                  y = 185 },
        }
        self.progressX = 0
        self.timeline2 = { phase = 1, firstClearX = nil, secondClearX = nil, leftReinforceTimer = nil, leftReinforceSpawned = false, leftWarningFired = false, leftWarningSecondTimer = nil, bossIntro = false }
    end
end

function Play:keypressed(key)
    if key == 'h' then
        self.showHitboxes = not self.showHitboxes
        return
    end
    if (self.levelEndTriggered or self.bossDefeatTimer) and key ~= 'p' and key ~= 'escape' then return end
    if key == 'p' then
        Gamestate.push(Pause, self)
    elseif key == 'escape' then
        Gamestate.switch(Menu)
    elseif key == 'up' or key == 'w' then
        self.player:jump()
    elseif key == 'space' then
        self.player:tryStartShot()
    end
end

local function collides(ax, ay, aw, ah, bx, by, bw, bh)
    return ax < bx + bw and ax + aw > bx and
           ay < by + bh and ay + ah > by
end

local function bulletBounds(b)
    local bw = b.hitboxWidth or b.width
    local bh = b.hitboxHeight or b.height
    local bx = b.x + (b.hitboxXOffset or 0)
    local by = b.y + (b.hitboxYOffset or 0)
    return bx, by, bw, bh
end

local function playerHitbox(p)
    return p.x + p.hitboxXOffset, p.y + p.hitboxYOffset, p.currentHitboxWidth, p.currentHitboxHeight
end
local function tickCorpses(corpses, dt)
    for i = #corpses, 1, -1 do
        local c = corpses[i]
        if c.ttl then
            c.ttl = c.ttl - dt
            if c.ttl <= 0 then table.remove(corpses, i) end
        end
    end
end

function Play:update(dt)
    local PLAYER_BULLET_HIT_KILL_DELAY = 0.11

    local worldWidth = self.levelWidth
    self.player.minX, self.player.maxX = 0, worldWidth - self.player.width
    MAX_WORLD_X = worldWidth

    if self.levelIntroFadeAlpha > 0 and (not self.levelEndTriggered) and (not self.bossDefeatTimer) then
        self.levelIntroFadeAlpha = math.max(0, self.levelIntroFadeAlpha - (dt / LEVEL_START_FADE_IN_TIME))
    end

    if self.levelEndTriggered then
        self.player.inputLocked = true
        self.player:update(dt)
        self.levelEndTimer = self.levelEndTimer + dt
        if self.levelEndPhase == 'await_ground' then
            if self.player.onGround then
                self.levelEndPhase = 'idle'
                self.levelEndTimer = 0
                self.player.currentSprite = self.player.sprites.idle
            end
        elseif self.levelEndPhase == 'idle' and self.levelEndTimer >= LEVEL_END_IDLE_TIME then
            self.levelEndPhase = 'cheer'
            self.player.forceCheer = true
            self.player.currentSprite = self.player.sprites.cheer
        end
        if self.levelEndPhase == 'cheer' and self.levelEndTimer > LEVEL_END_CHEER_TIME then
            local t = (self.levelEndTimer - LEVEL_END_CHEER_TIME) / LEVEL_END_FADE_TIME
            self.levelFadeAlpha = math.max(0, math.min(1, t))
        end
        if self.level == 1 and self.levelFadeAlpha >= 1 then
            Gamestate.switch(Play, 2, self.player.score, self.player.lives)
        end
        return
    end
    if self.bossDefeatTimer then
        self.player.inputLocked = true
        self.player:update(dt)
        self.bossDefeatTimer = self.bossDefeatTimer - dt
        tickCorpses(self.corpses, dt)
        if self.bossDefeatPhase == 'await_ground' then
            if self.player.onGround then
                self.bossDefeatPhase = 'idle'
                self.bossDefeatPhaseTimer = 0
                self.player.currentSprite = self.player.sprites.idle
            end
        elseif self.bossDefeatPhase == 'idle' then
            self.bossDefeatPhaseTimer = self.bossDefeatPhaseTimer + dt
            if self.bossDefeatPhaseTimer >= LEVEL_END_IDLE_TIME then
                self.bossDefeatPhase = 'cheer'
                self.player.forceCheer = true
                self.player.currentSprite = self.player.sprites.cheer
            end
        end
        local fadeStart = BOSS_WIN_WAIT - BOSS_WIN_FADE_TIME
        if self.bossDefeatTimer <= BOSS_WIN_FADE_TIME then
            local t = (BOSS_WIN_FADE_TIME - self.bossDefeatTimer) / BOSS_WIN_FADE_TIME
            self.levelFadeAlpha = math.max(0, math.min(1, t))
        elseif self.bossDefeatTimer > fadeStart then
            self.levelFadeAlpha = 0
        end
        if self.bossDefeatTimer <= 0 and self.levelFadeAlpha >= 1 then
            self:saveScore(self.player.score)
            Gamestate.switch(Win, self.player.score)
        end
        return
    end

    self.player.inputLocked = false
    self.player:update(dt)
    if self.level == 1 then
        local target = self.player.x - VIRTUAL_WIDTH * 0.35
        target = math.max(0, math.min(target, worldWidth - VIRTUAL_WIDTH))
        if self.combatLockCameraX then target = self.combatLockCameraX end
        self.cameraTargetX = target
        local t = math.min(1, dt * CAMERA_EASE_SPEED)
        self.cameraX = self.cameraX + (self.cameraTargetX - self.cameraX) * t
        self.bgScroll = self.cameraX
        self.progressX = math.max(self.progressX or 0, self.cameraX)
        Enemy.updateCarEvent(dt, self.cameraX, self.enemies)

        local noCombatActors = (#self.enemies == 0) and (not (Enemy.carEvent and Enemy.carEvent.active))
        local tl = self.timeline
        if tl.phase == 1 and self.progressX >= 320 then
            spawnBikersRight(self.enemies, self.cameraX, 2, 85)
            self.enemies[#self.enemies - 1].forceEnterDir = -1
            self.enemies[#self.enemies].forceEnterDir = -1
            tl.phase = 2
        elseif tl.phase == 2 and noCombatActors then
            tl.firstClearX = self.progressX
            tl.phase = 3
        elseif tl.phase == 3 and tl.firstClearX and self.progressX >= tl.firstClearX + 200 then
            Enemy.startCarEvent(self.cameraX)
            tl.phase = 4
        elseif tl.phase == 4 and noCombatActors then
            tl.secondClearX = self.progressX
            tl.phase = 5
        elseif tl.phase == 5 and tl.secondClearX and (not tl.flankWarned) and self.progressX >= tl.secondClearX + 130 then
            spawnLeftWarningShot(self.bullets, self.cameraX, 'biker', GROUND_Y - ENEMY_H * 0.72)
            tl.flankWarned = true
        elseif tl.phase == 5 and tl.secondClearX and self.progressX >= tl.secondClearX + 200 then
            tl.thirdTriggerX = self.progressX
            Enemy.startCarEvent(self.cameraX)
            spawnBikerLeft(self.enemies, self.cameraX)
            self.enemies[#self.enemies].forceEnterDir = 1
            tl.phase = 6
        elseif tl.phase == 6 and noCombatActors then
            tl.finalClearX = self.progressX
            tl.phase = 7
        end

        if self.progressX >= self.levelEndX then
            self.levelEndTriggered = true
            self.levelEndTimer = 0
            self.levelFadeAlpha = 0
            self.levelEndPhase = 'await_ground'
            self.player.forceCheer = false
            self.combatLockCameraX = self.cameraX
            self.player.minX, self.player.maxX = self.player.x, self.player.x
            return
        end
    else
        local target = self.player.x - VIRTUAL_WIDTH * 0.35
        target = math.max(0, math.min(target, worldWidth - VIRTUAL_WIDTH))
        if self.combatLockCameraX then target = self.combatLockCameraX end
        self.cameraTargetX = target
        local t = math.min(1, dt * CAMERA_EASE_SPEED)
        self.cameraX = self.cameraX + (self.cameraTargetX - self.cameraX) * t
        self.bgScroll = self.cameraX
        self.progressX = math.max(self.progressX or 0, self.cameraX)

        local tl = self.timeline2
        local noCombatActors = (#self.enemies == 0) and (self.boss == nil)
        if tl and tl.phase == 1 and self.progressX >= LEVEL2_ENC1_TRIGGER then
            spawnSkeletonsRight(self.enemies, self.cameraX, 1, 90)
            tl.phase = 2
        elseif tl and tl.phase == 2 and noCombatActors then
            tl.firstClearX = self.progressX
            tl.phase = 3
        elseif tl and tl.phase == 3 and tl.firstClearX and self.progressX >= tl.firstClearX + LEVEL2_TO_ENC2 then
            spawnSkeletonsRight(self.enemies, self.cameraX, 2, 92)
            tl.leftReinforceTimer = 0.6
            tl.leftReinforceSpawned = false
            tl.leftWarningFired = false
            tl.leftWarningSecondTimer = nil
            tl.phase = 4
        elseif tl and tl.phase == 4 then
            if self.combatLockCameraX and (not tl.leftWarningFired) then
                spawnLeftWarningShot(self.bullets, self.cameraX, 'enemy2', GROUND_Y - ENEMY2_H * 1.05)
                tl.leftWarningFired = true
                tl.leftWarningSecondTimer = 0.22
            end
            if self.combatLockCameraX and tl.leftWarningSecondTimer then
                tl.leftWarningSecondTimer = tl.leftWarningSecondTimer - dt
                if tl.leftWarningSecondTimer <= 0 then
                    spawnLeftWarningShot(self.bullets, self.cameraX, 'enemy2', GROUND_Y - ENEMY2_H * 1.00)
                    tl.leftWarningSecondTimer = nil
                end
            end
            if self.combatLockCameraX and (not tl.leftReinforceSpawned) and tl.leftReinforceTimer then
                tl.leftReinforceTimer = tl.leftReinforceTimer - dt
                if tl.leftReinforceTimer <= 0 then
                    spawnSkeletonLeft(self.enemies, self.cameraX)
                    spawnSkeletonLeft(self.enemies, self.cameraX - 70)
                    tl.leftReinforceSpawned = true
                end
            end
            if noCombatActors then
                if not tl.leftReinforceSpawned then
                    if not tl.leftWarningFired then
                        spawnLeftWarningShot(self.bullets, self.cameraX, 'enemy2', GROUND_Y - ENEMY2_H * 1.05)
                        spawnLeftWarningShot(self.bullets, self.cameraX, 'enemy2', GROUND_Y - ENEMY2_H * 1.00)
                        tl.leftWarningFired = true
                        tl.leftWarningSecondTimer = nil
                    end
                    spawnSkeletonLeft(self.enemies, self.cameraX)
                    spawnSkeletonLeft(self.enemies, self.cameraX - 70)
                    tl.leftReinforceSpawned = true
                    tl.leftReinforceTimer = nil
                else
                    tl.secondClearX = self.progressX
                    tl.phase = 5
                end
            end
        elseif tl and tl.phase == 5 and tl.secondClearX and self.progressX >= tl.secondClearX + LEVEL2_TO_BOSS then
            self.combatLockCameraX = self.cameraX
            self.cameraTargetX = self.combatLockCameraX
            self.boss = Boss.create(self.combatLockCameraX + VIRTUAL_WIDTH + 80, VIRTUAL_HEIGHT * 0.16)
            self.bossEntering = true
            tl.bossIntro = true
            tl.phase = 6
        end
    end

    if self.player:consumeShotRequest() then
        local dir = self.player.facingRight and 1 or -1
        local bx  = self.player.facingRight and (self.player.x + self.player.width) or self.player.x
        table.insert(self.bullets, Bullet.create(bx, self.player.y + PLAYER_H * 0.3, dir, 'player'))
    end

    for i = #self.bullets, 1, -1 do
        self.bullets[i]:update(dt)
        if self.bullets[i].dead then table.remove(self.bullets, i) end
    end
    tickCorpses(self.corpses, dt)

    local px, py, pw, ph = playerHitbox(self.player)

    for ei = #self.enemies, 1, -1 do
        local e = self.enemies[ei]
        if e.forceEnterDir then
            local forceMult = e.forceEnterSpeedMult or 8.0
            e.x = e.x + e.forceEnterDir * (e.speed * forceMult) * dt
            if e.forceEnterDir < 0 and (e.x + e.width <= self.cameraX + VIRTUAL_WIDTH - 8) then
                e.forceEnterDir = nil
            elseif e.forceEnterDir > 0 and (e.x >= self.cameraX + 8) then
                e.forceEnterDir = nil
            end
        end
        if self.combatLockCameraX then
            e.minX, e.maxX = self.combatLockCameraX, self.combatLockCameraX + VIRTUAL_WIDTH - e.width
        else
            e.minX, e.maxX = 0, worldWidth - e.width
        end
        if not e.forceEnterDir then
            e:update(dt, self.player, self.bullets)
        end

        for bi = #self.bullets, 1, -1 do
            local b = self.bullets[bi]
            local bx, by, bw, bh = bulletBounds(b)
            if b.source == 'player' and not b.dead then
                if collides(bx, by, bw, bh, e.x, e.y, e.width, e.height) then
                    e.health = e.health - 1

                    b:startDelayedKill(PLAYER_BULLET_HIT_KILL_DELAY)

                    if e.health <= 0 then
                        self.player.score = self.player.score + 10
                        local corpseImg = e.deadSprite or self.bikerDeadSprite or self.enemy2DeadSprite
                        if corpseImg then
                            local isEnemy2Corpse = e.isEnemy2 == true
                            local corpseFlip = e.facingRight == true
                            if (not isEnemy2Corpse) and (not corpseFlip) and love.math.random() < 0.25 then
                                corpseFlip = true
                            end
                            table.insert(self.corpses, {
                                x = e.x,
                                y = e.y + e.height * (isEnemy2Corpse and 0.52 or 0.15),
                                img = corpseImg,
                                ttl = isEnemy2Corpse and 1.0 or nil,
                                scale = isEnemy2Corpse and (e.width / corpseImg:getWidth()) or nil,
                                flip = corpseFlip,
                            })
                        end
                        table.remove(self.enemies, ei)
                        break
                    end
                end
            end
        end

        local isBiker = e.jabTimer ~= nil
        if not isBiker and collides(px, py, pw, ph, e.x, e.y, e.width, e.height) then
            self.player:takeDamage(1)
        end
    end

    if self.level == 1 then
        local visibleEnemy = false
        for _, e in ipairs(self.enemies) do
            if onScreenX(e.x, e.width, self.cameraX) then visibleEnemy = true; break end
        end
        local visibleCar = carOnScreen(self.cameraX)
        if visibleEnemy or visibleCar then
            if not self.combatLockCameraX then self.combatLockCameraX = self.cameraX end
            self.cameraTargetX = self.combatLockCameraX
            self.bgScroll = self.cameraX
            self.player.minX = self.cameraX
            self.player.maxX = self.cameraX + VIRTUAL_WIDTH - self.player.width
            if self.player.x < self.player.minX then self.player.x = self.player.minX
            elseif self.player.x > self.player.maxX then self.player.x = self.player.maxX end
        else
            self.combatLockCameraX = nil
        end
    else
        local visibleEnemy = false
        for _, e in ipairs(self.enemies) do
            if onScreenX(e.x, e.width, self.cameraX) then visibleEnemy = true; break end
        end
        local forceBossLock = self.boss ~= nil
        local visibleBoss = self.boss and onScreenX(self.boss.x, self.boss.width, self.cameraX)
        if visibleEnemy or visibleBoss or forceBossLock then
            if not self.combatLockCameraX then self.combatLockCameraX = self.cameraX end
            self.cameraTargetX = self.combatLockCameraX
            self.bgScroll = self.cameraX
            self.player.minX = self.cameraX
            self.player.maxX = self.cameraX + VIRTUAL_WIDTH - self.player.width
            if self.player.x < self.player.minX then self.player.x = self.player.minX
            elseif self.player.x > self.player.maxX then self.player.x = self.player.maxX end
        else
            self.combatLockCameraX = nil
        end
    end

    for bi = #self.bullets, 1, -1 do
        local b = self.bullets[bi]
        local bx, by, bw, bh = bulletBounds(b)
        if (b.source == 'biker' or b.source == 'enemy2' or b.source == 'boss') and not b.dead then
            if collides(bx, by, bw, bh, px, py, pw, ph) then
                b.dead = true
                self.player:takeDamage(b.damage)
            end
        end
    end

    local carHit = Enemy.getCarHitbox()
    if carHit and collides(
        carHit.x, carHit.y, carHit.w, carHit.h,
        px, py, pw, ph
    ) then
        self.player:takeDamage(carHit.damage)
        Enemy.markCarHitPlayer()
    end

    if self.boss then
        if self.combatLockCameraX then
            self.boss.arenaMinX = self.combatLockCameraX + VIRTUAL_WIDTH * 0.08
            self.boss.arenaMaxX = self.combatLockCameraX + VIRTUAL_WIDTH - self.boss.width - VIRTUAL_WIDTH * 0.08
        else
            self.boss.arenaMinX = VIRTUAL_WIDTH * 0.08
            self.boss.arenaMaxX = VIRTUAL_WIDTH - self.boss.width - VIRTUAL_WIDTH * 0.08
        end
        if self.bossEntering then
            self.boss.x = self.boss.x - 240 * dt
            if self.boss.x + self.boss.width <= self.cameraX + VIRTUAL_WIDTH - 24 then
                self.bossEntering = false
            end
        else
            self.boss:update(dt, self.player, self.bullets)
        end
        for bi = #self.bullets, 1, -1 do
            local b = self.bullets[bi]
            local bx, by, bw, bh = bulletBounds(b)
            if b.source == 'player' and not b.dead then
                local bossHB = self.boss:getHitbox()
                if collides(bx, by, bw, bh, bossHB.x, bossHB.y, bossHB.w, bossHB.h) then
                    b:startDelayedKill(PLAYER_BULLET_HIT_KILL_DELAY)
                    self.boss.health = self.boss.health - 1
                end
            end
        end

        if self.boss.health <= 0 then
            local wasGrounded = self.player.onGround
            self.player.score = self.player.score + 20
            table.insert(self.corpses, {
                x = self.boss.x,
                y = self.boss.y + self.boss.height * 0.20,
                img = self.boss.deadSprite,
                ttl = 1.0,
                scale = self.boss.width / self.boss.deadSprite:getWidth(),
                flip = self.boss.facingRight == true,
            })
            self.boss = nil
            self.bullets = {}
            self.player.forceCheer = false
            self.bossDefeatPhase = wasGrounded and 'idle' or 'await_ground'
            self.bossDefeatPhaseTimer = 0
            if wasGrounded then self.player.currentSprite = self.player.sprites.idle end
            self.player.minX, self.player.maxX = self.player.x, self.player.x
            self.levelFadeAlpha = 0
            self.bossDefeatTimer = BOSS_WIN_WAIT
        end
    end
end

function Play:saveScore(score)
    local scores = HighScore.loadScores()
    table.insert(scores, score)
    table.sort(scores, function(a, b) return a > b end)
    while #scores > 3 do table.remove(scores) end
    HighScore.saveScores(scores)
end

function Play:draw()
    if self.level == 2 then
        self:drawBackground()
    else
        self:drawBackground()
        love.graphics.setColor(0.35, 0.25, 0.15)
        love.graphics.rectangle('fill', 0, GROUND_Y, VIRTUAL_WIDTH, VIRTUAL_HEIGHT - GROUND_Y)
    end
    love.graphics.setColor(1, 1, 1)

    love.graphics.push()
    love.graphics.translate(-self.cameraX, 0)

    for _, corpse in ipairs(self.corpses) do
        local img = corpse.img
        local scale = corpse.scale or (ENEMY_W / img:getWidth())
        love.graphics.setColor(1, 1, 1)
        if corpse.flip then
            love.graphics.draw(img, corpse.x + img:getWidth() * scale, corpse.y, 0, -scale, scale)
        else
            love.graphics.draw(img, corpse.x, corpse.y, 0, scale, scale)
        end
    end

    Enemy.drawCarEvent()
    for _, e in ipairs(self.enemies) do e:draw() end
    if self.boss then self.boss:draw() end
    self.player:draw()
    for _, b in ipairs(self.bullets) do b:draw() end
    if self.showHitboxes then self:drawHitboxes() end
    love.graphics.pop()
    if self.boss then self.boss:drawHUD() end

    self:drawHUD()

    local fadeAlpha = math.max(self.levelFadeAlpha or 0, self.levelIntroFadeAlpha or 0)
    if fadeAlpha > 0 then
        love.graphics.setColor(0, 0, 0, fadeAlpha)
        love.graphics.rectangle('fill', 0, 0, VIRTUAL_WIDTH, VIRTUAL_HEIGHT)
        love.graphics.setColor(1, 1, 1, 1)
    end
end

function Play:drawHitboxes()
    local px, py, pw, ph = playerHitbox(self.player)
    love.graphics.setColor(0.2, 1, 0.2, 0.95)
    love.graphics.rectangle('line', px, py, pw, ph)

    love.graphics.setColor(1, 0.25, 0.25, 0.95)
    for _, e in ipairs(self.enemies) do
        local ex = e.x + (e.hitboxXOffset or 0)
        local ey = e.y + (e.hitboxYOffset or 0)
        local ew = e.hitboxWidth or e.width
        local eh = e.hitboxHeight or e.height
        love.graphics.rectangle('line', ex, ey, ew, eh)
    end

    love.graphics.setColor(1, 0.6, 0.1, 0.95)
    for _, b in ipairs(self.bullets) do
        if not b.dead then
            local bx, by, bw, bh = bulletBounds(b)
            love.graphics.rectangle('line', bx, by, bw, bh)
        end
    end

    if self.boss then
        local hb = self.boss:getHitbox()
        love.graphics.setColor(0.7, 0.4, 1, 0.95)
        love.graphics.rectangle('line', hb.x, hb.y, hb.w, hb.h)
    end

    local car = Enemy.getCarHitbox()
    if car then
        love.graphics.setColor(0.95, 0.95, 0.2, 0.95)
        love.graphics.rectangle('line', car.x, car.y, car.w, car.h)
    end

    love.graphics.setColor(1, 1, 1, 1)
end

function Play:drawBackground(from, to)
    from = from or 1
    to   = to   or #self.bgLayers
    for i = from, to do
        local layer = self.bgLayers[i]
        if not layer then break end
        local img    = layer.img
        local scaleX = layer.scaleX or layer.scale or (VIRTUAL_HEIGHT / img:getHeight())
        local scaleY = layer.scaleY or layer.scale or (VIRTUAL_HEIGHT / img:getHeight())
        local scaledW = img:getWidth() * scaleX
        local offset
        if layer.nonLoop then
            offset = math.min(self.bgScroll * layer.speed, math.max(0, scaledW - VIRTUAL_WIDTH))
        else
            offset = (self.bgScroll * layer.speed) % scaledW
        end
        love.graphics.setColor(1, 1, 1)
        local y = layer.y or 0
        love.graphics.draw(img, -offset, y, 0, scaleX, scaleY)
        if not layer.nonLoop then
            love.graphics.draw(img, scaledW - offset, y, 0, scaleX, scaleY)
        end
    end
end

function Play:drawHUD()
    love.graphics.setFont(gFonts.small)

    local hpMax = self.player.maxHealthLevel or 20
    local hpNow = math.max(0, self.player.healthLevel or 0)
    local hpRatio = math.min(1, hpNow / hpMax)
    local hpUnitW = VIRTUAL_WIDTH * 0.008
    local barW = math.max(VIRTUAL_WIDTH * 0.13, hpMax * hpUnitW)
    local barH = VIRTUAL_HEIGHT * 0.018
    local barX = VIRTUAL_WIDTH * 0.02
    local barY = VIRTUAL_HEIGHT * 0.025
    local panelPad = 4
    local lineGap = 4
    local textCol = {0.96, 0.92, 0.76, 1}
    local panelCol = {0.18, 0.13, 0.09, 0.86}
    local hpBackCol = {0.28, 0.07, 0.05, 0.92}
    local hpFillCol = {0.12, 0.62, 0.16, 0.98}

    local livesText = 'Lives: ' .. self.player.lives
    local scoreText = 'Score: ' .. self.player.score
    local locationText = (self.level == 2) and 'Location: Dripstone Cave' or 'Location: Sandy Shores'
    local levelText = 'Level: ' .. self.level
    local infoW = math.max(
        gFonts.small:getWidth(livesText),
        gFonts.small:getWidth(scoreText),
        gFonts.small:getWidth(levelText)
    ) + panelPad * 2
    local infoLineH = gFonts.small:getHeight()
    local infoH = infoLineH * 3 + lineGap * 2 + panelPad * 2
    local infoX = barX
    local infoY = barY + barH + 6

    local hpPanelW = barW + gFonts.small:getWidth('HP') + 12 + panelPad * 2
    local hpPanelH = barH + panelPad * 2
    local hpPanelX = barX - panelPad
    local hpPanelY = barY - panelPad

    local rightW = gFonts.small:getWidth(locationText) + panelPad * 2
    local rightH = infoLineH + panelPad * 2
    local rightX = VIRTUAL_WIDTH - rightW - VIRTUAL_WIDTH * 0.02
    local rightY = barY - panelPad

    love.graphics.setColor(panelCol)
    love.graphics.rectangle('fill', hpPanelX, hpPanelY, hpPanelW, hpPanelH, 3, 3)
    love.graphics.rectangle('fill', infoX, infoY, infoW, infoH, 3, 3)
    love.graphics.rectangle('fill', rightX, rightY, rightW, rightH, 3, 3)

    love.graphics.setColor(hpBackCol)
    love.graphics.rectangle('fill', barX, barY, barW, barH)
    love.graphics.setColor(hpFillCol)
    love.graphics.rectangle('fill', barX, barY, barW * hpRatio, barH)

    love.graphics.setColor(textCol)
    love.graphics.print('HP', barX + barW + 6, barY - 4)
    love.graphics.print(livesText, infoX + panelPad, infoY + panelPad)
    love.graphics.print(scoreText, infoX + panelPad, infoY + panelPad + infoLineH + lineGap)
    love.graphics.print(levelText, infoX + panelPad, infoY + panelPad + (infoLineH + lineGap) * 2)
    love.graphics.print(locationText, rightX + panelPad, rightY + panelPad)
end

