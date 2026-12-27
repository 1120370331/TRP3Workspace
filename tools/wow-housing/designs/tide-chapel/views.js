(()=>{
 const photographs=/*VIEWS*/;
 const photo=document.getElementById("still"),total=photographs.length;
 let at=0;
 const id=n=>String(n).padStart(2,"0");
 const points=[[50,72],[50,93],[50,43],[13,50],[87,50],[69,13],[50,19]];
 function show(n){
   at=(n+total)%total;
   const v=photographs[at];
   photo.src=v.src;photo.alt=v.title;
   $("shotTitle").textContent=v.title;
   $("caption").textContent=v.caption;
   $("index").textContent=id(at+1)+" / "+id(total);
   for(const link of document.querySelectorAll("[data-shot]"))link.setAttribute("aria-pressed",Number(link.dataset.shot)===at);
 }
 for(const [i,v] of photographs.entries()){
   const item=button(v.title,()=>show(i));item.dataset.shot=i;
   item.prepend(create("i","",id(i+1)));$("chShots").append(item);
   if(points[i]){
     const pin=button(i+1,()=>show(i),"ch-pin");
     pin.dataset.shot=i;pin.title=v.title;pin.setAttribute("aria-label",v.title);
     pin.style.left=points[i][0]+"%";pin.style.top=points[i][1]+"%";$("planNav").append(pin);
   }
 }
 $("planBase").src=photographs.find(v=>v.key==="plan").src;
 $("backShot").onclick=()=>show(at-1);$("nextShot").onclick=()=>show(at+1);
 photo.onclick=()=>{if(document.fullscreenElement)document.exitFullscreen();else photo.requestFullscreen?.().catch(()=>{})};
 photo.onkeydown=e=>{if(e.key==="Enter")photo.click()};
 window.addEventListener("keydown",e=>{
   if(!document.body.classList.contains("album"))return;
   if(e.key==="ArrowLeft")show(at-1);if(e.key==="ArrowRight")show(at+1);
 });
 function page(){
   document.body.classList.toggle("album",!["#blueprint","#collection"].includes(location.hash));
   document.title="静潮礼拜堂 · "+(document.body.classList.contains("album")?"建筑图册":location.hash==="#collection"?"收集清单":"复刻图");
 }
 show(0);page();window.addEventListener("hashchange",page);
})();
