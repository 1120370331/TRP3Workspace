// Only visual decoding and native drawing travel with the independent root.
import {createHash} from 'node:crypto';
import {compileLua} from './lua-compile.mjs';
import {makeBootstrap} from './item-game-bootstrap.mjs';
export function makeSnapshotTemplate(sourceFiles, manifest, workflow, scanSecurity) {
  const modules=['core','scene-document','model-scene-native','snapshot-codec','snapshot-viewer'];
  for(const name of modules)if(!sourceFiles[name])throw new Error(`Missing standalone snapshot module: ${name}`);
  const debug=`local G=args._G\nif not G then return end\nlocal assert,error=G.assert,G.error\nlocal E={}\n${modules.map(name=>`do local install=(function()\n${sourceFiles[name]}\nend)();install(E,G)end`).join('\n')}\nlocal ok,why=G.pcall(E.openSnapshot,args)\nif not ok then effect("text",args,"[三维截图] "..G.tostring(why),1)end\n`;
  const code=compileLua(debug,{minify:true}).code;
  const hash=createHash('sha256').update(JSON.stringify([code,manifest.publisher,manifest.target])).digest('hex');
  const rootId='P'+hash.slice(0,16);const boot=makeBootstrap(rootId);
  // Read-only open: do not grow each photograph with boot/status or game-save vars.
  const launch=`local G=args._G\nif not G or not args.object or args.object.id~="${rootId}" then effect("text",args,"请从背包打开截图并允许该道具的脚本。",1);return end\nlocal ok,why=G.pcall(G.TRP3_API.script.runWorkflow,args,"o","wf_bootstrap")\nif not ok then effect("text",args,"[三维截图] "..G.tostring(why),1)end`;
  const root={TY:'IT',MD:{MO:'EX',V:1,CB:manifest.publisher,SB:manifest.publisher,CD:manifest.createdAt,SD:manifest.createdAt,tV:manifest.target.extendedBuild,dV:manifest.target.extendedDisplayVersion,LO:'zhCN'},
    BA:{NA:'三维截图',IC:'inv_misc_map_01',DE:'独立的固定视角三维截图；场景数据随本道具交易。',US:true,WE:0,VA:0},US:{SC:'onUse',AC:'打开截图'},LI:{OU:'onUse'},HA:[],IN:{},
    SC:{onUse:{ST:{'1':{t:'list',e:[{id:'secure_macro',args:[boot.macro]}],n:'2'},'2':{t:'delay',d:boot.delay,n:'3'},'3':{t:'list',e:[{id:'script',args:[launch]}]}}},wf_bootstrap:workflow(code)}};
  Object.assign(root,scanSecurity(rootId,root));
  return {rootId,definition:root,readerHash:hash,sourceBytes:Buffer.byteLength(code),modules};
}
