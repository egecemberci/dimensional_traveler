HighScore = {}

local FILE = 'highscores.txt'

function HighScore:enter()
    self.scores = HighScore.loadScores()
end

function HighScore:update(dt)
end

function HighScore:keypressed(key)
    if key == 'escape' or key == 'return' or key == 'enter' then
        Gamestate.switch(Menu)
    end
end

function HighScore:draw()
    love.graphics.clear(0.05, 0.05, 0.1)

    love.graphics.setColor(1, 1, 1)
    love.graphics.setFont(gFonts.large)
    love.graphics.printf('High Scores', 0, VIRTUAL_HEIGHT * 0.08, VIRTUAL_WIDTH, 'center')

    love.graphics.setFont(gFonts.medium)
    for i = 1, 3 do
        local score = self.scores[i] or 0
        love.graphics.printf(i .. '.   ' .. score, 0, VIRTUAL_HEIGHT * 0.35 + (i - 1) * (VIRTUAL_HEIGHT * 0.14), VIRTUAL_WIDTH, 'center')
    end

    love.graphics.setFont(gFonts.small)
    love.graphics.setColor(0.6, 0.6, 0.6)
    love.graphics.printf('Press Enter or Escape to return', 0, VIRTUAL_HEIGHT - 24, VIRTUAL_WIDTH, 'center')
    love.graphics.setColor(1, 1, 1)
end

function HighScore.loadScores()
    local scores = {}
    if love.filesystem.getInfo(FILE) then
        for line in love.filesystem.lines(FILE) do
            table.insert(scores, tonumber(line))
        end
    end
    while #scores < 3 do
        table.insert(scores, 0)
    end
    return scores
end

function HighScore.saveScores(scores)
    local data = ''
    for _, s in ipairs(scores) do
        data = data .. tostring(s) .. '\n'
    end
    love.filesystem.write(FILE, data)
end

return HighScore
