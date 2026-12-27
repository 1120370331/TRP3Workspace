#!/usr/bin/env node
import { randomInt } from 'node:crypto';
import { mkdir, writeFile } from 'node:fs/promises';
import { join } from 'node:path';

const starters = {
  script: `local count = (tonumber(getVar(args, "o", "uses")) or 0) + 1
setVar(args, "o", "uses", count)
effect("text", args, "这是第 " .. count .. " 次使用。", 1)
`,
  ui: `return function(M, G)
    function M.boot(args)
        local frame = M.state.frame
        if not frame then
            frame = G.CreateFrame("Frame", nil, G.UIParent)
            frame:SetSize(240, 80)
            frame:SetPoint("CENTER")
            local close = G.CreateFrame("Button", nil, frame, "UIPanelButtonTemplate")
            close:SetSize(180, 28)
            close:SetPoint("CENTER")
            close:SetText("道具已打开 · 点击关闭")
            close:SetScript("OnClick", function() frame:Hide() end)
            M.state.frame = frame
        end
        frame:Show()
    end
end
`,
  game: `return function(ctx, modules)
    local count = ctx.save.data.count or 0
    local function showCount()
        ctx.ui.notify("计数 " .. count, true)
    end
    return {
        onStart = function()
            showCount()
            ctx.ui.button("加一", function()
                count = count + 1
                showCount()
            end)
        end,
        onSave = function() return { count = count } end,
    }
end
`,
};

function identity(now) {
  const [day, month, year, hour, minute, second] = [
    now.getDate(), now.getMonth() + 1, now.getFullYear() % 100,
    now.getHours(), now.getMinutes(), now.getSeconds(),
  ].map(value => String(value).padStart(2, '0'));
  const alphabet = '0123456789ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz';
  const suffix = Array.from({ length: 5 }, () => alphabet[randomInt(alphabet.length)]).join('');
  const createdAt = `${day}/${month}/${year} ${hour}:${minute}:${second}`;
  return { rootId: month + day + hour + minute + second + suffix, createdAt, savedAt: createdAt };
}

async function create([slug, name, publisher, mode = 'script', ...extra]) {
  if (!slug || !name?.trim() || !publisher || !Object.hasOwn(starters, mode) || extra.length) {
    throw new Error('npm run new -- <slug> "道具名" "角色名-服务器名" [script|ui|game]');
  }
  if (!/^[a-z][a-z0-9]*(?:-[a-z0-9]+)*$/.test(slug) || /^(con|prn|aux|nul|com\d|lpt\d)$/.test(slug)) {
    throw new Error('slug 请用小写字母开头，只使用小写字母、数字和单个连字符。');
  }
  if (!/^[^\s-]+-[^\s-]+$/.test(publisher)) throw new Error('请填写游戏内的角色名-服务器名。');

  const game = mode === 'game';
  const entry = game ? 'game.lua' : 'main.lua';
  const manifest = {
    slug, name, description: name, icon: 'inv_inscription_scroll', actionText: '使用',
    publisher, ...identity(new Date()), objectVersion: 1, releaseVersion: '1.0.0',
    target: { extendedBuild: 1061, extendedDisplayVersion: '2.3.5' },
    ...(game ? {
      gameId: slug.replaceAll('-', '_'), engineApiVersion: 1, saveVersion: 1,
      entry, content: 'content.json', packages: [], build: { profile: 'release' },
    } : { entry: { source: entry, mode } }),
  };
  const dir = join('items', slug);
  await mkdir('items', { recursive: true });
  await mkdir(dir); // Fail on an existing project, even if it is incomplete.
  const write = (file, data) => writeFile(join(dir, file), data, { flag: 'wx' });
  const json = value => JSON.stringify(value, null, 2) + '\n';
  await write(entry, starters[mode]);
  if (game) await write('content.json', json({
    viewport: { width: 640, height: 400 }, limits: { maxEntities: 1 },
    controls: {}, prefabs: {}, actions: {}, levels: {}, assets: {}, sounds: {}, music: {}, items: {},
  }));
  await write('item.json', json(manifest));
  console.log(`已创建 ${dir}（${mode}，${manifest.rootId}）。编辑 ${entry} 和 item.json 后运行 npm run build -- items/${slug}${game ? ' --update-lock' : ''}`);
}

create(process.argv.slice(2)).catch(error => {
  console.error(error.message);
  process.exitCode = 1;
});
