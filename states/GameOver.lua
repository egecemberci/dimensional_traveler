GameOver = {}

function GameOver:enter(score)
    self.score     = score or 0
    self.selection = 1
    self.options   = { 'Retry', 'Main Menu' }

    local scores = HighScore.loadScores()
    table.insert(scores, self.score)
    table.sort(scores, function(a, b) return a > b end)
    while #scores > 3 do table.remove(scores) end
    HighScore.saveScores(scores)
end

function GameOver:update(dt)
end

function GameOver:keypressed(key)
    if key == 'up' or key == 'w' or key == 'down' or key == 's' then
        self.selection = 3 - self.selection
    elseif key == 'return' or key == 'enter' then
        if self.selection == 1 then
            Gamestate.switch(Play)
        else
            Gamestate.switch(Menu)
        end
    end
end

function GameOver:draw()
    love.graphics.clear(0.1, 0, 0)

    love.graphics.setColor(1, 1, 1)
    love.graphics.setFont(gFonts.large)
    love.graphics.printf('Game Over', 0, VIRTUAL_HEIGHT * 0.12, VIRTUAL_WIDTH, 'center')

    love.graphics.setFont(gFonts.medium)
    love.graphics.printf('Score: ' .. self.score, 0, VIRTUAL_HEIGHT * 0.40, VIRTUAL_WIDTH, 'center')

    for i, option in ipairs(self.options) do
        local y = VIRTUAL_HEIGHT * 0.56 + (i - 1) * (VIRTUAL_HEIGHT * 0.12)
        if i == self.selection then
            love.graphics.setColor(1, 0.4, 0.4)
        else
            love.graphics.setColor(1, 1, 1)
        end
        love.graphics.printf(option, 0, y, VIRTUAL_WIDTH, 'center')
    end
    love.graphics.setColor(1, 1, 1)
end
