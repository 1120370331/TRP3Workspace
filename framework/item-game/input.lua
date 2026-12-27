return function(E, G)
    local pcall = G.pcall
    function E.newInput(session)
        local host, frame = session.host, session.view.frame
        local self = { mode = "observe", down = {}, previous = {}, pressed = {}, blocked = {}, actionPress = {}, eventEdges={} }
        local controls = session.content.controls or { left = {"A", "LEFT"}, right = {"D", "RIGHT"}, jump = {"SPACE"}, attack = {"J"}, fire = {"K"} }
        local keyActions = {}
        local requested,reason,detail,nextAttempt,lastKey,lastSource=false,nil,nil,0,nil,nil
        local eventOwned,polledHeld={},{}
        for action, keys in pairs(controls) do
            for _, key in ipairs(keys) do keyActions[key] = keyActions[key] or {}; keyActions[key][#keyActions[key] + 1] = action end
        end
        local function reset()
            self.mode = "observe"; self.down = {}; self.previous = {}; self.pressed = {}; self.actionPress = {}; self.blocked = {};self.eventEdges={}
            eventOwned={};polledHeld={};lastKey=nil;lastSource=nil
            if frame.SetPropagateKeyboardInput then pcall(frame.SetPropagateKeyboardInput, frame, true) end
            if frame.EnableKeyboard then pcall(frame.EnableKeyboard, frame, false) end
        end
        local function waitFor(why,err)
            if self.mode=="capture" or reason~=why then reset()end
            reason=why;detail=err and tostring(err):sub(1,160) or nil
            return false,why
        end
        function self.release()
            requested=false;reason=nil;detail=nil;nextAttempt=0;reset()
        end
        function self.acquire()
            if session.stopping then return false,"session_stopped" end
            requested=true;nextAttempt=host.now()+.25
            if session.paused then return waitFor("paused")end
            if not host.environment().allowed then return waitFor("input_context_blocked")end
            if host.textFocused()then return waitFor("text_focus")end
            if not frame.EnableKeyboard or not frame.SetPropagateKeyboardInput then return waitFor("keyboard_capture_unavailable")end
            if self.mode=="capture"then return true end
            reset()
            local ok, err = pcall(frame.EnableKeyboard, frame, true)
            if not ok then reset();return waitFor("keyboard_capture_failed",err)end
            ok, err = pcall(frame.SetPropagateKeyboardInput, frame, true)
            if not ok then reset();return waitFor("keyboard_capture_failed",err)end
            self.mode = "capture";reason=nil;detail=nil
            for key in pairs(keyActions) do self.blocked[key] = host.keyDown(key) == true end
            return true
        end
        function self.wantsCapture()return requested end
        function self.status()return {mode=self.mode,requested=requested,reason=reason,detail=detail,lastKey=lastKey,source=lastSource}end
        local function handle(key, down)
            if session.stopping or self.mode~="capture" then return end
            if host.textFocused()then waitFor("text_focus");return end
            if key == "ESCAPE" and down and self.mode == "capture" then
                session.requestClose("escape")
                -- Closing or pausing releases capture; consume the handled Escape.
                pcall(frame.SetPropagateKeyboardInput, frame, false); return
            end
            pcall(frame.SetPropagateKeyboardInput, frame, keyActions[key] == nil)
            if not keyActions[key] then return end
            local was=self.down[key]
            eventOwned[key]=true;lastKey=key;lastSource="event"
            if not down or not was then polledHeld[key]=nil end
            self.down[key] = down
            if down and not was and not self.blocked[key] then
                for _,action in ipairs(keyActions[key])do self.actionPress[action]=true end
                self.eventEdges[key]=true;session.perf.increment("inputEdges")
            end
            if not down then self.blocked[key] = nil end
        end
        frame:SetScript("OnKeyDown", function(_, key) handle(key, true) end)
        frame:SetScript("OnKeyUp", function(_, key) handle(key, false) end)
        function self.poll()
            if session.stopping or session.paused then return end
            if host.textFocused() then waitFor("text_focus"); return end
            if requested and self.mode~="capture" then
                if host.now()>=nextAttempt then self.acquire()end
                if self.mode~="capture"then return end
            elseif not requested then reason=nil end
            for key, actions in pairs(keyActions) do
                local value = host.keyDown(key)
                if self.mode=="capture" and eventOwned[key]then
                    -- An unconfirmed false/nil poll must not erase a native down
                    -- event. Once polling has seen this press, it can recover a
                    -- missed key-up (e.g. a release outside the game window).
                    if self.down[key] and value==true then polledHeld[key]=true
                    elseif value==false and polledHeld[key]then self.down[key]=false;polledHeld[key]=nil end
                elseif value ~= nil then self.down[key] = value end
                if self.down[key] == false then self.blocked[key] = nil end
                local active = self.down[key] == true and not self.blocked[key]
                if active and not self.previous[key] and not self.eventEdges[key] then
                    for _, action in ipairs(actions) do self.actionPress[action] = true end
                    session.perf.increment("inputEdges")
                    if not eventOwned[key]then lastKey=key;lastSource="poll"end
                end
                self.previous[key] = active
            end
            self.eventEdges={}
        end
        function self.snapshot()
            local held = {}
            for action, keys in pairs(controls) do
                held[action] = false
                for _, key in ipairs(keys) do if self.down[key] and not self.blocked[key] then held[action] = true end end
            end
            local out = {
                moveX = (held.right and 1 or 0) - (held.left and 1 or 0),
                jumpPressed = self.actionPress.jump == true, attackPressed = self.actionPress.attack == true,
                firePressed = self.actionPress.fire == true, attackHeld = held.attack == true,
                held = held, pressed = E.util.copy(self.actionPress),
            }
            self.actionPress = {}; return out
        end
        function self.emitAction(action, phase)
            if controls[action] == nil then return false, "unknown_action" end
            if phase == "pressed" then self.actionPress[action] = true; return true end
            return false, "only_engine_action_edges_supported"
        end
        function self.readKey(key) return host.keyDown(key) end
        self.release()
        return self
    end
end
