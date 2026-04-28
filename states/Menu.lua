Menu = {}

function Menu:enter()
    self.selection = 1
    self.options   = { 'Start', 'High Scores', 'Quit' }
    self.timer     = 0
    self.scores    = HighScore.loadScores()
end

function Menu:update(dt)
    self.timer = self.timer + dt
end

function Menu:keypressed(key)
    if key == 'up' or key == 'w' then
        self.selection = math.max(1, self.selection - 1)
    elseif key == 'down' or key == 's' then
        self.selection = math.min(#self.options, self.selection + 1)
    elseif key == 'return' or key == 'enter' then
        if self.selection == 1 then
            Gamestate.switch(Play)
        elseif self.selection == 2 then
            Gamestate.switch(HighScore)
        elseif self.selection == 3 then
            love.event.quit()
        end
    end
end

function Menu:draw()
    love.graphics.clear(0.05, 0.05, 0.1)

    -- Title: top ~10% of screen
    love.graphics.setColor(1, 1, 1)
    love.graphics.setFont(gFonts.large)
    love.graphics.printf('The Dimensional Traveler', 0, VIRTUAL_HEIGHT * 0.08, VIRTUAL_WIDTH, 'center')

    -- Options: centered vertically (~40–60% of screen)
    love.graphics.setFont(gFonts.medium)
    for i, option in ipairs(self.options) do
        local y = VIRTUAL_HEIGHT * 0.38 + (i - 1) * (VIRTUAL_HEIGHT * 0.09)
        if i == self.selection then
            local pulse = 0.6 + 0.4 * math.abs(math.sin(self.timer * 4))
            love.graphics.setColor(pulse, 1, 0.3)
        else
            love.graphics.setColor(1, 1, 1)
        end
        love.graphics.printf(option, 0, y, VIRTUAL_WIDTH, 'center')
    end

    -- Top 3 scores: bottom ~20% of screen
    love.graphics.setFont(gFonts.small)
    love.graphics.setColor(0.7, 0.7, 0.7)
    love.graphics.printf('Top Scores', 0, VIRTUAL_HEIGHT * 0.76, VIRTUAL_WIDTH, 'center')
    for i = 1, 3 do
        local score = self.scores[i] or 0
        love.graphics.printf(i .. '.  ' .. score, 0, VIRTUAL_HEIGHT * 0.81 + (i - 1) * (VIRTUAL_HEIGHT * 0.06), VIRTUAL_WIDTH, 'center')
    end

    love.graphics.setColor(1, 1, 1)
end
