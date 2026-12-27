-- A bounded, non-modal inspector popup. Input never replaces the scene canvas.
return function(E,G)
    function E.newForms(session,view)
        local cache=E.formCache or {rows={}};E.formCache=cache
        local self={cache=cache};local definition
        local frame=cache.frame
        if not frame then
            frame=G.CreateFrame("Frame",nil,view.frame);cache.frame=frame
            frame:EnableMouse(true);frame:SetClampedToScreen(true)
            local bg=frame:CreateTexture(nil,"BACKGROUND");bg:SetAllPoints(frame);bg:SetColorTexture(.08,.105,.13,.99)
            local function label(size)
                local f=frame:CreateFontString(nil,"OVERLAY",size or "GameFontNormalSmall");f:SetJustifyH("LEFT");return f
            end
            cache.title=label("GameFontNormal");cache.title:SetPoint("TOPLEFT",16,-14);cache.title:SetSize(270,25)
            cache.hint=label();cache.hint:SetPoint("TOPLEFT",16,-44);cache.hint:SetSize(300,36)
            cache.error=label();cache.error:SetTextColor(1,.4,.3);cache.error:SetPoint("BOTTOMLEFT",16,46);cache.error:SetSize(300,36)
            local function button(text,x)
                local b=G.CreateFrame("Button",nil,frame,"UIPanelButtonTemplate");b:SetSize(92,26);b:SetPoint("BOTTOMRIGHT",x,12);b:SetText(text);return b
            end
            cache.apply=button("应用",-16);cache.cancel=button("取消",-116)
            cache.extra=button("",-216)
        end
        frame:SetParent(view.frame);frame:SetFrameLevel(view.frame:GetFrameLevel()+9000);frame:Hide()
        function self.isOpen()return definition~=nil end
        function self.close()
            definition=nil
            for _,row in ipairs(cache.rows)do row.edit:ClearFocus();row.edit:Hide();row.label:Hide()end
            cache.error:SetText("");frame:Hide()
        end
        local function submit(extra)
            if not definition or session.stopping then return end
            local def=definition;local values={}
            for i,field in ipairs(def.fields)do
                local raw=cache.rows[i].edit:GetText();local value=raw
                if field.kind=="number"then
                    value=raw==cache.rows[i].initialText and E.util.finite(field.value) and field.value or tonumber(raw)
                    if not E.util.finite(value) or (field.min and value<field.min) or (field.max and value>field.max) or (field.integer and value~=math.floor(value))then
                        local range=field.min and field.max and ("（"..field.min.." ～ "..field.max.."）") or ""
                        cache.error:SetText((field.label or field.id).."：请输入有效"..(field.integer and "整数" or "数值")..range);cache.rows[i].edit:SetFocus();return false
                    end
                elseif #raw>(field.maxLength or 120)then cache.error:SetText((field.label or field.id).."：内容过长");return false end
                values[field.id]=value
            end
            local fn=extra and def.onExtra or def.onApply
            local ok,result,why=G.pcall(fn,values)
            if not ok or result==false then
                cache.error:SetText(tostring(ok and why or result):sub(1,180));session.perf.note("form.rejected",{title=def.title,reason=tostring(ok and why or result):sub(1,180)});return false
            end
            if definition==def then self.close()end
            return true
        end
        function self.open(def)
            assert(type(def)=="table" and type(def.onApply)=="function" and #def.fields>=1 and #def.fields<=12,"invalid form")
            self.close();definition=def
            cache.title:SetText(def.title or "参数");cache.hint:SetText(def.hint or "Enter 应用 · Esc 取消")
            local columns=def.columns or (#def.fields>3 and 2 or 1)
            assert(columns==1 or columns==2,"invalid form columns")
            local rows=math.ceil(#def.fields/columns)
            local height=rows*58+160;local offset=math.min(124,math.max(44,view.frame:GetHeight()-height-12))
            frame:ClearAllPoints();frame:SetPoint("TOPRIGHT",view.frame,"TOPRIGHT",-18,-offset);frame:SetSize(336,height)
            for i,field in ipairs(def.fields)do
                local row=cache.rows[i]
                if not row then
                    row={};cache.rows[i]=row
                    row.label=frame:CreateFontString(nil,"OVERLAY","GameFontNormalSmall");row.label:SetJustifyH("LEFT")
                    row.edit=G.CreateFrame("EditBox",nil,frame,"InputBoxTemplate");row.edit:SetAutoFocus(false);row.edit:SetFontObject("ChatFontNormal")
                    row.edit:SetMultiLine(false)
                end
                local x=16+((i-1)%columns)*156;local y=84+math.floor((i-1)/columns)*58;local w=columns==1 and 300 or 144
                row.id=field.id
                row.label:ClearAllPoints();row.label:SetPoint("TOPLEFT",frame,"TOPLEFT",x,-y);row.label:SetSize(w,18);row.label:SetText(field.label or field.id);row.label:Show()
                row.edit:ClearAllPoints();row.edit:SetPoint("TOPLEFT",frame,"TOPLEFT",x+5,-y-23);row.edit:SetSize(w-10,25)
                local initial=tostring(field.value or "")
                if field.kind=="number" and E.util.finite(field.value)then
                    initial=field.integer and string.format("%.0f",field.value) or string.format("%.4f",field.value):gsub("0+$",""):gsub("%.$","")
                end
                row.initialText=initial
                row.edit:SetMaxLetters(field.maxLength or (field.kind=="number" and 24 or 120));row.edit:SetText(initial);row.edit:Show()
                row.edit:SetScript("OnEscapePressed",self.close);row.edit:SetScript("OnEnterPressed",function()submit(false)end)
                row.edit:SetScript("OnTabPressed",function()
                    row.edit:ClearFocus();local nextRow=cache.rows[i%#def.fields+1];nextRow.edit:SetFocus();nextRow.edit:HighlightText()
                end)
            end
            if def.onExtra then cache.extra:SetText(def.extraLabel or "重置");cache.extra:Show()else cache.extra:Hide()end
            frame:Show();cache.rows[1].edit:SetFocus();cache.rows[1].edit:HighlightText()
        end
        cache.apply:SetScript("OnClick",function()submit(false)end);cache.cancel:SetScript("OnClick",self.close)
        cache.extra:SetScript("OnClick",function()submit(true)end)
        session.scope.add(function()
            self.close();for _,b in ipairs({cache.apply,cache.cancel,cache.extra})do b:SetScript("OnClick",nil)end
            for _,r in ipairs(cache.rows)do for _,event in ipairs({"OnEscapePressed","OnEnterPressed","OnTabPressed"})do r.edit:SetScript(event,nil)end end
        end)
        return self
    end
    function E.installFormsContext(ctx,session,view)
        session.forms=E.newForms(session,view);ctx.ui.forms=session.forms
    end
end
