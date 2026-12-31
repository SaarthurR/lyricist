(() => {
  const endpoint = location.origin === "http://127.0.0.1:18438" ? "http://127.0.0.1:18437/event" : document.currentScript.dataset.endpoint
  if (!endpoint || navigator.globalPrivacyControl || navigator.doNotTrack === "1") return
  let id = crypto.randomUUID()
  try {
    id = localStorage.getItem("lyricist.visitor") || id
    localStorage.setItem("lyricist.visitor", id)
  } catch {}
  const ref = document.referrer && new URL(document.referrer)
  const source = ref && ref.origin !== location.origin ? ref.hostname.replace(/^www\./,"") : ""
  function send(type) {
    const body = JSON.stringify({id,type,source})
    if (!navigator.sendBeacon?.(endpoint,body))
      fetch(endpoint,{method:"POST",body,mode:"no-cors",credentials:"omit",keepalive:true}).catch(()=>{})
  }
  const visit = () => { if (!document.hidden) send("visit") }
  visit()
  setInterval(visit,25000)
  document.addEventListener("visibilitychange",visit)
  const link = document.querySelector("a.get")
  link.addEventListener("click",()=>send("click"))
  link.addEventListener("auxclick",e=>{if(e.button===1)send("click")})
})()
