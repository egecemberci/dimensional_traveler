local Gamestate = {currentState = nil, _stack = {}}

function Gamestate.switch(state, ...)
    if state and state.enter then
        state:enter(...)
    end
    Gamestate._stack = {}
    if state then table.insert(Gamestate._stack, state) end
    Gamestate.currentState = state
end

function Gamestate.push(state, ...)
    if state and state.enter then
        state:enter(...)
    end
    if state then table.insert(Gamestate._stack, state) end
    Gamestate.currentState = state
end

function Gamestate.pop(...)
    if #Gamestate._stack == 0 then return nil end
    table.remove(Gamestate._stack)
    local state = Gamestate._stack[#Gamestate._stack]
    Gamestate.currentState = state
    if state and state.resume then
        state:resume(...)
    end
    return state
end

function Gamestate.current()
    return Gamestate.currentState
end

function Gamestate.update(dt)
    local state = Gamestate.currentState
    if state and state.update then
        state:update(dt)
    end
end

function Gamestate.draw()
    local state = Gamestate.currentState
    if state and state.draw then
        state:draw()
    end
end

function Gamestate.keypressed(key)
    local state = Gamestate.currentState
    if state and state.keypressed then
        state:keypressed(key)
    end
end

return Gamestate
