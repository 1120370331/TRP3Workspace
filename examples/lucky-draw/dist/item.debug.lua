local slips = {
    "今天走小路。石桥下有人在等一封迟到的信。",
    "别急着赶最后一班船。码头的琴师还欠你一首曲子。",
    "给篝火添一根柴。下一个坐下来的人会带来好消息。",
    "进城时抬头看。蓝瓦屋顶上藏着一条近路。",
    "把第二块面包留给路上的狗。它知道泉水在哪里。",
    "若在岔路听见风铃，向左走，今晚能睡个好觉。",
}

local last = tonumber(getVar(args, "o", "lastSlip"))
local count = (tonumber(getVar(args, "o", "drawCount")) or 0) + 1
local index
if last and last >= 1 and last <= #slips then
    -- 在少一张签的范围内均匀抽取，跳过上一次的位置。
    index = math.random(#slips - 1)
    if index >= last then index = index + 1 end
else
    index = math.random(#slips)
end
setVar(args, "o", "lastSlip", index)
setVar(args, "o", "drawCount", count)
effect("text", args, "第 " .. count .. " 签 · " .. slips[index], 1)
