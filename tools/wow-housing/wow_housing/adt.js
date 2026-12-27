// AdvancedDecorationTools v2. The printable encoding uses the low six bits first.
const ADT = (()=>{
  const alphabet="abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789()";
  const maxBytes=2*1024*1024;
  const invalid=()=>{throw new Error("清单格式不正确，请重新复制完整的 ADT: 导出码。")};

  function printable(bytes){
    let out="",bits=0,buffer=0;
    for(const byte of bytes){
      buffer|=byte<<bits;
      bits+=8;
      while(bits>=6){
        out+=alphabet[buffer&63];
        buffer>>>=6;
        bits-=6;
      }
    }
    if(bits)out+=alphabet[buffer&63];
    return "ADT:"+out;
  }

  function decode(text){
    if(text.length>maxBytes||!text.startsWith("ADT:"))invalid();
    const data=text.slice(4).replace(/\s/g,"");
    if(data.length<2||data.length%4===1)invalid();
    const bytes=new Uint8Array(Math.floor(data.length*6/8));
    let cursor=0,bits=0,buffer=0;
    for(const char of data){
      const code=alphabet.indexOf(char);
      if(code<0)invalid();
      buffer|=code<<bits;
      bits+=6;
      if(bits>=8){
        bytes[cursor++]=buffer&255;
        buffer>>>=8;
        bits-=8;
      }
    }
    if(buffer)invalid();
    return bytes;
  }

  // An uncompressed DEFLATE block also works offline in browsers without CompressionStream.
  function stored(data){
    const bytes=new Uint8Array(data.length+5*Math.ceil(data.length/65535));
    for(let a=0,b=0;a<data.length;){
      const len=Math.min(65535,data.length-a);
      bytes.set([Number(a+len===data.length),len,len>>8,~len,(~len)>>8],b);
      bytes.set(data.subarray(a,a+len),b+5);
      a+=len;b+=5+len;
    }
    return bytes;
  }

  async function encode(items){
    if(!items.length)throw new Error("没有需要导出的家具。");
    const entries=items.map(([id,n])=>id+","+n).join(";");
    const raw=new TextEncoder().encode("v=2|t=clipboard|ts="+Math.floor(Date.now()/1000)+"|e="+entries);
    let compressor;
    try{compressor=new CompressionStream("deflate-raw")}
    catch{return printable(stored(raw))}
    const stream=new Blob([raw]).stream().pipeThrough(compressor);
    return printable(new Uint8Array(await new Response(stream).arrayBuffer()));
  }

  async function inflate(bytes){
    let decoder;
    try{decoder=new DecompressionStream("deflate-raw")}
    catch{throw new Error("当前浏览器不支持 ADT 解压，请用新版 Chrome 或 Edge 打开蓝图。")}
    const reader=new Blob([bytes]).stream().pipeThrough(decoder).getReader();
    const chunks=[];
    let length=0;
    try{
      for(;;){
        const {done,value}=await reader.read();
        if(done)break;
        length+=value.length;
        if(length>maxBytes){await reader.cancel();invalid()}
        chunks.push(value);
      }
      return await new Blob(chunks).text();
    }catch{invalid()}
  }

  async function parse(raw){
    const text=raw.trim(), stock=text.startsWith("WHI1;");
    if(!text||text.length>maxBytes)invalid();
    let kind="stock",entries;
    if(stock){
      entries=text.slice(5);
    }else{
      // ADT's optional 'a' field may contain personal settings. Never evaluate or keep it.
      const payload=await inflate(decode(text));
      const fields=new Map();
      for(const token of payload.split("|")){
        const split=token.indexOf("=");
        if(split<1)invalid();
        const k=token.slice(0,split);
        if(k==="a")continue;
        if(fields.has(k))invalid();
        fields.set(k,token.slice(split+1));
      }
      if(fields.get("v")!=="2")throw new Error("仅支持 ADT v2 临时板或已摆放清单。");
      kind=fields.get("t");
      if(!["placed","clipboard"].includes(kind)||!/^[1-9]\d{0,15}$/.test(fields.get("ts")))invalid();
      entries=fields.get("e");
    }
    if(!entries)invalid();
    const quantities=new Map();
    for(const token of entries.split(";")){
      const m=token.match(/^([1-9]\d{0,8})(?:,(\d{1,8}))?$/);
      if(!m)invalid();
      const id=Number(m[1]),n=Number(m[2]??1);
      if(stock?(m[2]===undefined||quantities.has(id)):n===0)invalid();
      const count=(quantities.get(id)||0)+n;
      if(count>99999999||quantities.size>=50000)invalid();
      quantities.set(id,count);
    }
    return {kind,quantities};
  }
  return {encode,parse};
})();
