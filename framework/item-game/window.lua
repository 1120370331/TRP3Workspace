-- Optional native window sizing. Logical canvas coordinates remain undistorted.
return function(E,G)
    function E.installWindowContext(ctx,session,view)
        local frame,cache=view.frame,view.cache
        local self={active=false,normal={width=1124,height=718},fullscreen=false};ctx.ui.window=self
        local baseResize=ctx.ui.resizeCanvas;local oldUpdate=view.update
        local resizing,applying=false,false
        local layoutW,layoutH,logicalW,logicalH,outerW,lastSurface,lastModel
        if not cache.windowToggle then
            cache.windowToggle=G.CreateFrame("Button",nil,frame,"UIPanelButtonTemplate")
            cache.windowToggle:SetSize(58,24);cache.windowToggle:SetPoint("TOPRIGHT",-44,-8)
            cache.windowGrip=G.CreateFrame("Button",nil,frame)
            cache.windowGrip:SetPoint("BOTTOMRIGHT",-2,2);cache.windowGrip:SetSize(22,22);cache.windowGrip:EnableMouse(true)
            local text=cache.windowGrip:CreateFontString(nil,"OVERLAY","GameFontNormal");text:SetAllPoints(cache.windowGrip);text:SetText("◢")
        end
        local toggle,grip=cache.windowToggle,cache.windowGrip
        toggle:SetFrameLevel(cache.close:GetFrameLevel());grip:SetFrameLevel(cache.close:GetFrameLevel())
        toggle:Hide();grip:Hide()
        local function bounded(w,h)
            local maxW,maxH=G.UIParent:GetWidth(),G.UIParent:GetHeight()
            return E.util.clamp(w,math.min(760,maxW),maxW),E.util.clamp(h,math.min(480,maxH),maxH)
        end
        local function fitRoots()
            if not self.enabled then return end
            local canvas=view.canvas;local w,h=session.content.viewport.width,session.content.viewport.height
            local cw,ch=canvas:GetWidth(),canvas:GetHeight();local sr=view.gameSurface and view.gameSurface.cache.root;local mr=session.modelScene and session.modelScene.root
            if layoutW==cw and layoutH==ch and logicalW==w and logicalH==h and outerW==frame:GetWidth() and lastSurface==sr and lastModel==mr then return end
            layoutW,layoutH,logicalW,logicalH,outerW,lastSurface,lastModel=cw,ch,w,h,frame:GetWidth(),sr,mr
            local scale=math.max(.1,math.min(cw/w,ch/h))
            local x,y=(cw/scale-w)/2,(ch/scale-h)/2
            for _,root in pairs({surface=sr,model=mr})do
                local key=tostring(w)..":"..h..":"..scale..":"..x..":"..y
                if root._igWindowLayout~=key then
                    root:ClearAllPoints();root:SetPoint("TOPLEFT",canvas,"TOPLEFT",x,-y);root:SetScale(scale);root._igWindowLayout=key
                end
            end
            local width=frame:GetWidth()
            cache.title:SetWidth(width-(self.active and 125 or 70));cache.logEdit:SetWidth(width-58);cache.logHeader:SetWidth(width-265)
        end
        local function rememberPosition()
            if frame.GetCenter and G.UIParent.GetCenter then
                local x,y=frame:GetCenter();local px,py=G.UIParent:GetCenter()
                if x and y and px and py then self.normal.x,self.normal.y=x-px,y-py end
            end
        end
        local function notify()
            session.perf.note("window.changed",self.state());ctx.save.request("window_preferences")
        end
        local function cancelInput()
            if session.modelScene then session.modelScene.cancelPointer()end
            if view.gameSurface then view.gameSurface.blurInputs()end
            if ctx.ui.forms then ctx.ui.forms.close()end
        end
        local function apply()
            if not self.active then toggle:Hide();grip:Hide();return end
            applying=true;frame:SetScale(1)
            if self.fullscreen then
                frame:ClearAllPoints();frame:SetPoint("CENTER",G.UIParent,"CENTER",0,0);frame:SetSize(G.UIParent:GetWidth(),G.UIParent:GetHeight())
                toggle:SetText("还原");grip:Hide()
            else
                self.normal.width,self.normal.height=bounded(self.normal.width,self.normal.height)
                frame:SetSize(self.normal.width,self.normal.height)
                frame:ClearAllPoints();frame:SetPoint("CENTER",G.UIParent,"CENTER",self.normal.x or 0,self.normal.y or 0)
                toggle:SetText("全屏");grip:Show()
            end
            cache.drag:ClearAllPoints();cache.drag:SetPoint("TOPLEFT");cache.drag:SetPoint("TOPRIGHT",frame,"TOPRIGHT",-112,0);cache.drag:SetHeight(33)
            if frame.SetResizable then frame:SetResizable(not self.fullscreen)end
            if frame.SetResizeBounds then local w,h=bounded(760,480);frame:SetResizeBounds(w,h,G.UIParent:GetWidth(),G.UIParent:GetHeight())end
            toggle:Show();outerW=nil;fitRoots();applying=false
        end
        function self.state()
            return {width=self.normal.width,height=self.normal.height,fullscreen=self.fullscreen,x=self.normal.x,y=self.normal.y}
        end
        -- Responsive apps can reflow inside the actual canvas instead of scaling
        -- a fixed aspect ratio. Preserve aspect even above logical canvas limits.
        function self.canvasSize()
            local w,h=math.max(240,view.canvas:GetWidth()),math.max(180,view.canvas:GetHeight())
            local scale=math.max(1,w/1600,h/1040)
            return w/scale,h/scale
        end
        function self.enable(state)
            self.enabled=true
            if type(state)=="table" then
                if E.util.finite(state.width) and E.util.finite(state.height)then self.normal.width,self.normal.height=bounded(state.width,state.height)end
                self.fullscreen=state.fullscreen==true
                if E.util.finite(state.x) and E.util.finite(state.y)then self.normal.x=E.util.clamp(state.x,-G.UIParent:GetWidth()/2,G.UIParent:GetWidth()/2);self.normal.y=E.util.clamp(state.y,-G.UIParent:GetHeight()/2,G.UIParent:GetHeight()/2)end
            end
            self.active=true;apply()
        end
        function self.setActive(enabled)
            if enabled then self.enabled=true end
            if self.active and not self.fullscreen then rememberPosition()end
            self.active=enabled==true
            if not self.active then
                frame:StopMovingOrSizing();resizing=false;toggle:Hide();grip:Hide()
                if frame.SetResizable then frame:SetResizable(false)end
            else apply()end
        end
        function self.setSize(w,h)
            if not E.util.finite(w) or not E.util.finite(h)then return false,"invalid_window_size"end
            cancelInput()
            self.normal.width,self.normal.height=bounded(w,h);self.fullscreen=false;apply();notify();return true
        end
        function self.toggleFullscreen()
            if not self.active then return end
            cancelInput()
            if not self.fullscreen then rememberPosition()end
            frame:StopMovingOrSizing();resizing=false;self.fullscreen=not self.fullscreen;apply();notify()
        end
        local function endResize()
            if not resizing then return end;frame:StopMovingOrSizing();resizing=false
            self.normal.width,self.normal.height=bounded(frame:GetWidth(),frame:GetHeight());fitRoots();notify()
        end
        toggle:SetScript("OnClick",self.toggleFullscreen)
        grip:SetScript("OnMouseDown",function(_,button)
            if button~="LeftButton" or not self.active or self.fullscreen then return end
            cancelInput()
            resizing=true;frame:StartSizing("BOTTOMRIGHT")
        end)
        grip:SetScript("OnMouseUp",endResize)
        frame:SetScript("OnSizeChanged",function(_,w,h)
            if self.active and resizing and not applying then self.normal.width,self.normal.height=bounded(w,h)end
            if not applying then fitRoots()end
        end)
        ctx.ui.resizeCanvas=function(w,h)
            applying=true;local ok,why=baseResize(w,h);applying=false
            if ok and self.active then apply()else fitRoots()end
            return ok,why
        end
        view.update=function()
            if oldUpdate then oldUpdate()end
            if resizing and G.IsMouseButtonDown and not G.IsMouseButtonDown("LeftButton")then endResize()end
            fitRoots()
        end
        session.scope.add(function()
            frame:StopMovingOrSizing();frame:SetScript("OnSizeChanged",nil);if frame.SetResizable then frame:SetResizable(false)end
            toggle:Hide();grip:Hide();toggle:SetScript("OnClick",nil);grip:SetScript("OnMouseDown",nil);grip:SetScript("OnMouseUp",nil)
        end)
    end
end
