Play = {}

-- ─── Background layer notes ────────────────────────────────────────────────
-- LEVEL 1 – Forest / Day
--   Layer 1 (sky / distant mountains): assets/sprites/forest/chiliad more sky.png
--   Layer 2 (mid-distance trees)     : assets/sprites/forest/TreesGood.png
--   Layer 3 (ground / shrubs)        : assets/sprites/forest/Ground1.png
--   Alternatives: TreesBad.png, Ground2.png, Ground3.png
--
-- LEVEL 2 – Cave / Night
--   Layer 1 (far cave wall)          : assets/sprites/cave/2026-04-28_01.01.54.png
--   Layer 2 (stalactites / mid)      : assets/sprites/cave/2026-04-28_01.00.19.png
--   Layer 3 (foreground frame)       : assets/sprites/cave/CaveFrame.png
-- ──────────────────────────────────────────────────────────────────────────

function Play:enter(level, prevScore, prevLives)
    self.level    = level    or 1
    self.bgScroll = 0

    -- Spawn player standing on the ground
    self.player       = Player.create(VIRTUAL_WIDTH * 0.06, GROUND_Y - PLAYER_H)
    self.player.score = prevScore or 0
    self.player.lives = prevLives or 3

    self.bullets = {}

    if self.level == 1 then
        self.enemies = {
            Enemy.create(VIRTUAL_WIDTH * 0.55, GROUND_Y - ENEMY_H),
            Enemy.create(VIRTUAL_WIDTH * 0.72, GROUND_Y - ENEMY_H),
        }
        self.bgLayers = {
            { img = love.graphics.newImage('assets/sprites/forest/chiliad more sky.png'), speed = 0.1 },
            { img = love.graphics.newImage('assets/sprites/forest/TreesGood.png'),        speed = 0.3 },
            { img = love.graphics.newImage('assets/sprites/forest/Ground1.png'),           speed = 0.6 },
        }
    else
        -- Ghasts float: place them at roughly 55 % and 40 % up from the ground
        self.enemies = {
            Enemy2.create(VIRTUAL_WIDTH * 0.55, GROUND_Y - ENEMY2_H * 4),
            Enemy2.create(VIRTUAL_WIDTH * 0.72, GROUND_Y - ENEMY2_H * 2.5),
        }
        self.bgLayers = {
            { img = love.graphics.newImage('assets/sprites/cave/2026-04-28_01.01.54.png'), speed = 0.1 },
            { img = love.graphics.newImage('assets/sprites/cave/2026-04-28_01.00.19.png'), speed = 0.3 },
            { img = love.graphics.newImage('assets/sprites/cave/CaveFrame.png'),           speed = 0.6 },
        }
    end

    self.boss = Boss.create(VIRTUAL_WIDTH - BOSS_W - VIRTUAL_WIDTH * 0.05,
                            GROUND_Y - BOSS_H)
end

function Play:keypressed(key)
    if key == 'p' then
        Gamestate.switch(Pause, self)
    elseif key == 'escape' then
        Gamestate.switch(Menu)
    elseif key == 'up' or key == 'w' then
        self.player:jump()
    elseif key == 'space' then
        local dir = self.player.facingRight and 1 or -1
        local bx  = self.player.facingRight
                    and (self.player.x + self.player.width)
                    or  self.player.x
        table.insert(self.bullets, Bullet.create(bx, self.player.y + PLAYER_H * 0.3, dir, 'player'))
        self.player.shootTimer = 0.2
    end
end

local function collides(ax, ay, aw, ah, bx, by, bw, bh)
    return ax < bx + bw and ax + aw > bx and
           ay < by + bh and ay + ah > by
end

function Play:update(dt)
    self.player:update(dt)
    self.bgScroll = self.player.x

    -- Bullets
    for i = #self.bullets, 1, -1 do
        self.bullets[i]:update(dt)
        if self.bullets[i].dead then table.remove(self.bullets, i) end
    end

    -- Enemies
    for ei = #self.enemies, 1, -1 do
        local e = self.enemies[ei]
        e:update(dt, self.player, self.bullets)

        -- Player bullets → enemy
        for bi = #self.bullets, 1, -1 do
            local b = self.bullets[bi]
            if b.source == 'player' and not b.dead then
                if collides(b.x, b.y, b.width, b.height,
                            e.x, e.y, e.width, e.height) then
                    b.dead   = true
                    e.health = e.health - 1
                    if e.health <= 0 then
                        self.player.score = self.player.score + 10
                        table.remove(self.enemies, ei)
                        break
                    end
                end
            end
        end

        -- Enemy body contact → player damage
        if collides(self.player.x, self.player.y,
                    self.player.width, self.player.currentHitboxHeight,
                    e.x, e.y, e.width, e.height) then
            self.player:takeDamage()
        end
    end

    -- Enemy / boss bullets → player
    for bi = #self.bullets, 1, -1 do
        local b = self.bullets[bi]
        if (b.source == 'enemy' or b.source == 'enemy2' or b.source == 'boss')
           and not b.dead then
            if collides(b.x, b.y, b.width, b.height,
                        self.player.x, self.player.y,
                        self.player.width, self.player.currentHitboxHeight) then
                b.dead = true
                self.player:takeDamage()
            end
        end
    end

    -- Boss
    self.boss:update(dt, self.player, self.bullets)
    for bi = #self.bullets, 1, -1 do
        local b = self.bullets[bi]
        if b.source == 'player' and not b.dead then
            if collides(b.x, b.y, b.width, b.height,
                        self.boss.x, self.boss.y,
                        self.boss.width, self.boss.height) then
                b.dead           = true
                self.boss.health = self.boss.health - 1
            end
        end
    end

    -- Level progression
    if self.boss.health <= 0 then
        if self.level == 1 then
            Gamestate.switch(Play, 2, self.player.score, self.player.lives)
        else
            self:saveScore(self.player.score)
            Gamestate.switch(Win, self.player.score)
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
    self:drawBackground()

    -- Ground strip (replace with a proper ground sprite by pointing Layer 3 to it)
    love.graphics.setColor(0.35, 0.25, 0.15)
    love.graphics.rectangle('fill', 0, GROUND_Y, VIRTUAL_WIDTH, VIRTUAL_HEIGHT - GROUND_Y)
    love.graphics.setColor(1, 1, 1)

    for _, e in ipairs(self.enemies) do e:draw() end
    self.boss:draw()
    self.player:draw()
    for _, b in ipairs(self.bullets) do b:draw() end

    self:drawHUD()
end

function Play:drawBackground()
    for _, layer in ipairs(self.bgLayers) do
        local img     = layer.img
        local scale   = VIRTUAL_HEIGHT / img:getHeight()
        local scaledW = img:getWidth() * scale
        local offset  = (self.bgScroll * layer.speed) % scaledW
        love.graphics.setColor(1, 1, 1)
        love.graphics.draw(img, -offset,          0, 0, scale, scale)
        love.graphics.draw(img, scaledW - offset, 0, 0, scale, scale)
    end
end

function Play:drawHUD()
    love.graphics.setFont(gFonts.small)

    -- Health bar dimensions scale with virtual canvas
    local barW = VIRTUAL_WIDTH  * 0.13
    local barH = VIRTUAL_HEIGHT * 0.018
    local barX = VIRTUAL_WIDTH  * 0.02
    local barY = VIRTUAL_HEIGHT * 0.025

    love.graphics.setColor(0.3, 0, 0)
    love.graphics.rectangle('fill', barX, barY, barW, barH)
    love.graphics.setColor(0.1, 0.8, 0.1)
    love.graphics.rectangle('fill', barX, barY, barW * (self.player.healthLevel / 5), barH)
    love.graphics.setColor(1, 1, 1)
    love.graphics.print('HP',               barX + barW + 4, barY)
    love.graphics.print('Lives: ' .. self.player.lives, barX, barY + barH + 4)
    love.graphics.print('Score: ' .. self.player.score, barX, barY + barH * 2 + 10)
    love.graphics.print('Level: ' .. self.level,        VIRTUAL_WIDTH - barW, barY)
end
