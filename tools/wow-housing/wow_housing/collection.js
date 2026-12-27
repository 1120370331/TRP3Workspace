// The local checklist tracks absolute available counts, independently from placement ticks.
const collection=(()=>{
  const key="whp-collection-1/"+collectionKey;
  const baseline=new Map(rows.map(r=>[r.id,r.stock]));
  let stock=new Map(baseline),reference=new Map(),kind="",filter="all",undo,serial=0,parsed;
  const kindName={placed:"ADT 已摆放",clipboard:"ADT 临时板",stock:"WHI1 库存"};
  const cards=new Map(),partial=new Map();
  const known=r=>stock.get(r.id)!=null;
  const need=r=>Math.max(0,r.quantity-(stock.get(r.id)??0));
  const status=r=>!known(r)?"unknown":need(r)?"short":"ready";
  const total=items=>items.reduce((n,pair)=>n+pair[1],0);
  const error=msg=>{text($("exchangeSummary"),msg);$("exchangeSummary").classList.add("error")};
  const saveNote=msg=>text($("saveNote"),msg);
  function restorePairs(pairs,nullable=false){
    if(!Array.isArray(pairs))return [];
    return pairs.filter(p=>Array.isArray(p)&&catalog.has(p[0])&&
      ((nullable&&p[1]===null)||(Number.isSafeInteger(p[1])&&p[1]>=0&&p[1]<=99999999)));
  }
  try{
    const last=JSON.parse(localStorage.getItem(key));
    if(last){
      for(const [id,n] of restorePairs(last.edits,true))stock.set(id,n);
      if(last.kind==="placed"||last.kind==="clipboard"){
        kind=last.kind;reference=new Map(restorePairs(last.comparison));
      }
      saveNote("已恢复本机进度");
    }else saveNote("修改后自动保存在此浏览器");
  }catch{saveNote("本机存储不可用，建议下载 CSV")}
  function save(){
    try{
      const edits=[...stock].filter(([id,n])=>n!==baseline.get(id));
      localStorage.setItem(key,JSON.stringify({edits,kind,comparison:[...reference]}));
      saveNote("已保存到此浏览器");
    }catch{saveNote("进度仅在本页有效，建议下载 CSV")}
  }
  function remember(){
    undo={stock:new Map(stock),partial:new Map(partial),reference,kind};
    $("undoStock").disabled=false;
  }
  function update(r,n,continued=false){
    if(n===stock.get(r.id))return;
    if(!continued)remember();
    if(n>=r.quantity&&need(r))partial.set(r.id,undo.stock.get(r.id));
    stock.set(r.id,n);save();renderStock();
  }
  function matches(r){
    const q=$("stockSearch").value.trim().toLowerCase();
    return (filter==="all"||(filter==="compare"?reference.has(r.id):filter===status(r)))&&
      (!q||[r.name,r.category,r.id,r.item].join(" ").toLowerCase().includes(q));
  }
  function makeCounter(r){
    const input=create("input");input.type="number";input.inputMode="numeric";
    input.min=0;input.max=99999999;input.placeholder="0";
    input.setAttribute("aria-label",r.name+" 已收集数量");
    let edited=false;
    input.onfocus=()=>{edited=false;input.select()};
    input.onkeydown=e=>{if(e.key==="Enter")input.blur()};
    input.oninput=()=>{
      if(!input.validity.valid)return;
      const n=input.value===""?null:input.valueAsNumber;
      if(n!==stock.get(r.id)){
        update(r,n,edited);edited=true;
      }
    };
    input.onblur=()=>{
      if(!input.validity.valid)saveNote("已收集数量须为非负整数，已恢复上次有效值");
      input.value=stock.get(r.id)??"";
      if(edited)renderStock();
    };
    const minus=button("−",()=>update(r,Math.max(0,stock.get(r.id)-1)));
    const plus=button("＋",()=>update(r,Math.min(99999999,(stock.get(r.id)??0)+1)));
    minus.setAttribute("aria-label","减少 "+r.name);plus.setAttribute("aria-label","增加 "+r.name);
    const counter=create("div","counter");counter.append(minus,input,plus);
    const bar=create("progress");bar.max=r.quantity;
    bar.setAttribute("aria-label",r.name+" 收集进度");
    const box=create("div","stock-editor");box.append(counter,bar);
    function sync(){
      const n=stock.get(r.id);
      if(document.activeElement!==input)input.value=n??"";
      minus.disabled=!n;plus.disabled=n===99999999;
      bar.value=Math.min(n??0,r.quantity);
    }
    sync();
    return {box,input,sync};
  }
  function remaining(r){
    const n=stock.get(r.id);
    if(!known(r))return "预计缺 "+r.quantity+" 件";
    if(n>r.quantity)return "已齐 · 多 "+(n-r.quantity)+" 件";
    return need(r)?"还缺 "+need(r)+" 件":"✓ 已收齐";
  }
  function updateCard(b,r){
    text(b,known(r)?"整宅已收 "+stock.get(r.id)+"/"+r.quantity:"填写已收集数量");
    b.dataset.status=status(r);
    b.title=r.name+" · "+remaining(r)+"，点击修改";
  }
  function cardButton(r,open){
    const b=button("",open,"edit-count");
    updateCard(b,r);
    return b;
  }
  let detail=null;
  function editDetail(r){
    const editor=makeCounter(r),balance=create("strong","balance",remaining(r));
    const panel=$("detailStock");
    panel.dataset.status=status(r);
    panel.replaceChildren(create("span","","已收集"),editor.box,balance);
    detail={r,editor,balance};
  }
  $("detail").addEventListener("close",()=>{detail=null});
  function buildRow(r){
    const tr=$("rows").insertRow(),s=byID.get(r.id)[0];
    tr.dataset.id=r.id;
    const check=create("input","check");check.type="checkbox";
    check.setAttribute("aria-label","收齐 "+r.name);
    check.onchange=()=>update(r,check.checked?r.quantity:(partial.has(r.id)?partial.get(r.id):0));
    tr.insertCell().append(check);
    const name=button("",()=>enlarge(s),"item-name"),info=create("span","",r.name);
    info.append(create("small","","#"+r.id+" · 物品 "+r.item));
    name.append(thumb(s),info);tr.insertCell().append(name);
    text(tr.insertCell(),r.quantity+" 件");
    const editor=makeCounter(r);
    tr.insertCell().append(editor.box);
    const balance=tr.insertCell(),compare=tr.insertCell();
    balance.className="balance";text(tr.insertCell(),r.cost);
    const nav=button("导航",()=>openNav(r),"find-source");
    nav.setAttribute("aria-label","收集导航 "+r.name);
    tr.insertCell().append(nav);
    cards.set(r.id,{tr,check,editor,balance,compare});
  }
  rows.forEach(buildRow);

  function renderStock(){
    let have=0,shown=0;
    const counts={ready:0,unknown:0,short:0,all:rows.length,compare:reference.size};
    if(!kind&&filter==="compare")filter="all";
    for(const r of rows){
      const {tr,check,editor,balance,compare}=cards.get(r.id);
      const n=stock.get(r.id),state=status(r);
      have+=Math.min(n??0,r.quantity);
      counts[state]++;
      check.checked=state==="ready";
      editor.sync();
      text(balance,remaining(r));
      // Keep the row under the cursor while entering several digits in a filtered list.
      tr.dataset.status=state;tr.hidden=document.activeElement!==editor.input&&!matches(r);
      if(!tr.hidden)shown++;
      compare.hidden=!kind;text(compare,reference.get(r.id)??"—");
      const card=$("d"+r.id)?.querySelector(".edit-count");
      if(card)updateCard(card,r);
    }
    if(detail){
      detail.editor.sync();
      text(detail.balance,remaining(detail.r));
      $("detailStock").dataset.status=status(detail.r);
    }
    text($("collected"),have+"/"+steps.length);
    text($("progressNum"),have+" / "+steps.length);
    $("stockProgress").max=steps.length||1;$("stockProgress").value=have;
    text($("stockLeft"),(counts.unknown?"预计还缺 ":"还缺 ")+(steps.length-have)+" 件");
    text($("stockStats"),"已齐 "+counts.ready+" / "+rows.length+" 种"+
      (counts.unknown?"　·　"+counts.unknown+" 种未填，按 0 件估算":""));
    text($("houseTitle"),rooms[0].name+" · "+rows.length+" 种家具，合计 "+steps.length+" 件");
    for(const b of $("filters").children){
      const value=b.dataset.show;
      b.hidden=value==="compare"&&!kind;b.setAttribute("aria-pressed",value===filter);
      if(!b.dataset.label)b.dataset.label=b.textContent;
      text(b,b.dataset.label+" "+counts[value]);
    }
    $("compareNotice").hidden=$("refTitle").hidden=!kind;
    if(kind){
      text($("compareNote"),kindName[kind]+"对照 · 匹配 "+reference.size+" 种，仅作参考，未计入已备数量。");
      text($("refTitle"),kindName[kind]);
    }
    $("noItems").hidden=shown!==0;
    text($("stockCount"),"显示 "+shown+" / "+rows.length+" 种");
    $("saveCsv").disabled=shown===0;$("exportList").disabled=rows.length===0;
  }
  for(const b of $("filters").children)b.onclick=()=>{filter=b.dataset.show;renderStock()};
  $("stockSearch").oninput=renderStock;
  $("clearCompare").onclick=()=>{remember();reference=new Map();kind="";save();renderStock()};
  $("undoStock").onclick=()=>{
    if(!undo)return;
    stock=undo.stock;kind=undo.kind;reference=undo.reference;
    partial.clear();for(const [id,n] of undo.partial)partial.set(id,n);
    undo=null;$("undoStock").disabled=true;save();renderStock();
  };
  $("resetStock").onclick=()=>{
    if(!confirm("恢复所有家具在蓝图导出时的初始数量？此操作不会清除 ADT 对照或摆放进度。"))return;
    remember();stock=new Map(baseline);partial.clear();save();renderStock();
  };
  $("saveCsv").onclick=()=>{
    const lines=[["家具ID","名称","物品ID","需求","已收集","还缺","预算",kindName[kind]||"ADT 对照"]];
    for(const r of rows.filter(matches))lines.push([r.id,r.name,r.item,r.quantity,stock.get(r.id)??"待核对",
      known(r)?need(r):"预计 "+need(r),r.cost,reference.get(r.id)??""]);
    const quote=v=>'"'+String(v).replace(/^(\s*[=+@-])/,"'$1").replaceAll('"','""')+'"';
    const csv="\ufeff"+lines.map(values=>values.map(quote).join(",")).join("\r\n");
    const url=URL.createObjectURL(new Blob([csv],{type:"text/csv;charset=utf-8"}));
    const link=create("a");link.download="整宅收集进度.csv";link.href=url;link.click();
    setTimeout(()=>URL.revokeObjectURL(url),1000);
  };

  // Compute the displayed preview and the import payload from the same filtered entries.
  const dialog=$("transfer"),area=$("exchangeText");
  function describe(items,summary){
    text($("exchangeSummary"),summary);
    const nodes=document.createDocumentFragment();
    for(const [id,n] of items){
      const row=create("div");
      row.append(create("span","",catalog.get(id).name+"  #"+id),create("b","","× "+n));
      nodes.append(row);
    }
    $("exchangeItems").replaceChildren(nodes);
  }
  function clearPreview(){
    parsed=null;
    $("exchangeSummary").classList.remove("error");
    $("copyCode").disabled=true;$("compare").hidden=$("asStock").hidden=true;
    describe([],"");
    return ++serial;
  }
  function showDialog(mode){
    const input=mode==="read";
    clearPreview();area.value="";area.hidden=false;area.readOnly=!input;
    $("copyCode").hidden=input;
    $("inOptions").hidden=!input;$("outOptions").hidden=mode!=="adt";
    $("placeOptions").hidden=mode!=="place";
    $("navOptions").hidden=mode!=="nav";
    $("stops").hidden=true;
    dialog.classList.toggle("routes",mode==="nav");
    $("exchangeItems").hidden=mode==="nav";
    text($("transferTitle"),input?"导入清单":mode==="adt"?"导出到 ADT 临时板":"按蓝图连续拿取");
    text($("copyCode"),mode==="adt"?"复制 ADT 码":"复制摆放指引");
    dialog.showModal();dialog.scrollTop=0;if(input)area.focus();
  }
  function close(){serial++;area.value="";parsed=null;dialog.close()}
  $("dismiss").onclick=close;
  dialog.oncancel=close;
  $("pasteList").onclick=()=>showDialog("read");
  let single=null;
  function merchantList(targets){
    const wanted=new Set(targets.map(r=>r.id)), covered=new Set();
    const stops=vendors.map(v=>({...v,ids:v.ids.filter(id=>wanted.has(id))}))
      .filter(v=>v.ids.length).sort((a,b)=>b.ids.length-a.ids.length||a.zone-b.zone);
    $("vendors").replaceChildren();
    $("stops").hidden=!targets.length;
    $("stops").querySelector("h3").hidden=!stops.length;
    $("stops").querySelector("p").hidden=!stops.length;
    const zones=new Map(stops.map(v=>[v.zone,v.zoneName||"地图 #"+v.zone]));
    const picker=$("merchantZone");
    $("zonePicker").hidden=zones.size<2;
    picker.replaceChildren(new Option("全部地区","all"));
    for(const [id,name] of zones)picker.add(new Option(name,id));
    picker.onchange=()=>{
      for(const card of $("vendors").children)card.hidden=picker.value!=="all"&&picker.value!==card.dataset.zone;
    };
    for(const v of stops){
      const card=create("div","stop"), info=create("div");
      card.dataset.zone=v.zone;
      const command="/tway #"+v.zone+" "+v.x+" "+v.y+" "+v.name;
      const copy=button("复制 TomTom",async()=>{
        try{await navigator.clipboard.writeText(command);text(copy,"已复制 ✓")}
        catch{window.prompt("复制这一行，在游戏聊天框中执行",command)}
      });
      info.append(create("b","",v.name+(v.faction?" · "+v.faction:"")),
                  create("small","",zones.get(v.zone)+"　"+v.x+" / "+v.y));
      const goods=v.ids.map(id=>{
        covered.add(id);
        const row=catalog.get(id);
        return row.name+(known(row)?need(row)?" × "+need(row):"（已齐）":"（待核对）");
      });
      info.append(create("div","",goods.join("、")));
      card.append(info,copy);$("vendors").append(card);
    }
    const unknown=targets.filter(r=>!covered.has(r.id));
    text($("noVendor"),unknown.length?unknown.length+" 种没有可核对的商人坐标，请在游戏内查看来源。":"");
  }
  function navText(){
    clearPreview();
    const range=$("navRange").value==="house"?rows:rows.filter(matches);
    const targets=single?[single]:range.filter(r=>need(r)>0&&(known(r)||$("navUnknown").checked));
    const pending=targets.filter(r=>need(r)>0);
    // Send full goals as well as web shortfalls so the game never subtracts inventory twice.
    const list=pending.map(r=>[r.id,r.quantity,known(r)?need(r):"?"].join(","));
    area.value=list.length?"WHN1;"+list.join(";"):"";
    area.hidden=!list.length;
    $("copyCode").hidden=$("copyCode").disabled=!list.length;
    text($("copyCode"),"复制导航码");
    const missing=pending.reduce((n,r)=>n+(known(r)?need(r):0),0);
    text($("exchangeSummary"),list.length?list.length+" 种 · 已知缺 "+missing+" 件 · 待核对 "+
      pending.filter(r=>!known(r)).length+" 种":single?"已收齐，可查看商人信息。":"当前范围没有需导航的家具。");
    merchantList(targets);
  }
  function openNav(row){
    single=row;
    showDialog("nav");
    text($("transferTitle"),row?"收集导航 · "+row.name:"收集导航");
    $("navRange").value="visible";$("navUnknown").checked=true;
    $("navFilters").hidden=!!row;
    navText();
  }
  $("navigateList").onclick=()=>openNav(null);
  $("navRange").onchange=$("navUnknown").onchange=navText;
  area.oninput=async()=>{
    const token=clearPreview();
    if(!area.value.trim())return;
    try{
      const {kind:source,quantities}=await ADT.parse(area.value);
      if(token!==serial)return;
      const items=[...quantities].filter(([id])=>catalog.has(id));
      if(!items.length){error("没有与本蓝图匹配的家具，现有记录未变。");return}
      parsed={source,items};
      const skip=quantities.size-items.length;
      describe(items,kindName[source]+" · 匹配 "+items.length+" 种 "+total(items)+" 件"+
        (skip?"，忽略清单外 "+skip+" 种":"")+(source==="stock"?"。只更新匹配项。":"。对照不会修改收集进度。"));
      $("compare").hidden=source==="stock";$("asStock").hidden=false;
      text($("asStock"),source==="stock"?"更新已收集数量":"将这些数量设为已收集");
    }catch(e){if(token===serial)error(e.message)}
  };
  $("compare").onclick=()=>{
    if(!parsed)return;
    remember();kind=parsed.source;reference=new Map(parsed.items);
    close();filter="all";$("stockSearch").value="";save();renderStock();
  };
  $("asStock").onclick=()=>{
    if(!parsed)return;
    if(parsed.source!=="stock"&&!confirm(kindName[parsed.source]+"无法证明有可用库存。确定把匹配的 "+parsed.items.length+" 种家具数量覆盖为已收集数量吗？"))return;
    remember();
    for(const [id,n] of parsed.items){stock.set(id,n);partial.delete(id)}
    close();filter="all";$("stockSearch").value="";save();renderStock();
  };
  async function produce(){
    const token=clearPreview();
    text($("copyCode"),"复制 ADT 码");
    area.value="";
    const amount=$("amount").value, all=amount==="required";
    $("unknownOption").hidden=all;
    const source=$("range").value==="house"?rows:rows.filter(matches);
    const items=[];let unknown=0;
    for(const r of source){
      if(!all&&!known(r)&&!$("includeUnknown").checked)continue;
      let qty=all?r.quantity:need(r);
      if(amount==="delta")qty=Math.max(0,qty-(reference.get(r.id)||0));
      if(qty>0){
        items.push([r.id,qty]);
        if(!all&&!known(r))unknown++;
      }
    }
    if(!items.length){error("当前范围没有可导出的家具，试试扩大范围或切换数量选项。");return}
    describe(items,"本次导出 "+items.length+" 种 "+total(items)+" 件"+(unknown?"，含 "+unknown+" 种待核对家具。":"。"));
    try{
      const code=await ADT.encode(items);
      if(token!==serial)return;
      area.value=code;$("copyCode").disabled=false;
    }catch(e){if(token===serial)error(e.message)}
  }
  $("exportList").onclick=()=>{
    showDialog("adt");
    $("range").value="visible";
    $("includeUnknown").checked=true;
    $("amount").querySelector('[value="delta"]').disabled=kind!=="clipboard";
    $("amount").value=kind==="clipboard"?"delta":"missing";
    produce();
  };
  for(const name of ["amount","range","includeUnknown"])$(name).onchange=produce;
  $("copyCode").onclick=async()=>{
    const token=serial;
    area.focus();area.select();
    try{
      await navigator.clipboard.writeText(area.value);
      if(token===serial)text($("copyCode"),"已复制 ✓");
    }catch{
      if(token===serial)text($("copyCode"),"已选中，请按 Ctrl+C");
    }
  };

  function placeText(){
    clearPreview();
    text($("copyCode"),"复制摆放指引");
    const ids=($("placeRange").value==="room"?visible:steps).filter(s=>!$("pendingOnly").checked||!done.has(s.number));
    area.value=ids.length?"WHP1;"+ids.map(s=>placement[s.number-1]).join(";"):"";
    $("copyCode").disabled=!ids.length;
    text($("exchangeSummary"),ids.length?"共 "+ids.length+" 件，按蓝图顺序拿取。每件由你点击确认落点。":"此范围没有待摆家具。");
  }
  $("placeRange").onchange=$("pendingOnly").onchange=placeText;
  $("copyPlacement").onclick=()=>{
    showDialog("place");
    $("placeRange").value="room";$("pendingOnly").checked=true;
    placeText();
  };

  function switchView(){
    const collecting=location.hash==="#collection";
    document.body.classList.toggle("collecting",collecting);
    $("collectLink").href=collecting?"#blueprint":"#collection";
    $("collectLink").firstChild.nodeValue=collecting?"← 返回蓝图":"收集清单 ";
    $("collected").hidden=collecting;
    window.scrollTo(0,0);
  }
  window.addEventListener("hashchange",switchView);
  switchView();renderStock();
  return {editDetail,cardButton};
})();
