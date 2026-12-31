import { DurableObject } from "cloudflare:workers"
import { timingSafeEqual } from "node:crypto"
import page from "./index.html"

const hour = 3600000
const day = 24 * hour
const empty = status => new Response(null, {status})

export class Visits extends DurableObject {
  constructor(ctx, env) {
    super(ctx, env)
    this.sql = ctx.storage.sql
    this.sql.exec(`CREATE TABLE IF NOT EXISTS visits(
      slot INTEGER, visitor TEXT, seen INTEGER, clicks INTEGER,
      source TEXT, country TEXT, device TEXT, PRIMARY KEY(slot,visitor))`)
    this.sql.exec("CREATE INDEX IF NOT EXISTS recent ON visits(seen)")
  }

  record(id, click, source, country, device) {
    const now = Date.now()
    this.sql.exec(`INSERT INTO visits VALUES(?,?,?,?,?,?,?)
      ON CONFLICT(slot,visitor) DO UPDATE SET seen=excluded.seen, clicks=clicks+excluded.clicks`,
      Math.floor(now/hour)*hour, id, now, click, source, country, device)
    return true
  }

  report(range) {
    const now = Date.now()
    const start = Math.floor(now/day)*day
    const since = range === "all" ? 0 : start - (Number(range)-1)*day
    const unit = range === "1" ? hour : day
    const query = (fields, suffix="") => this.sql.exec(`SELECT ${fields} FROM visits WHERE slot>=? ${suffix}`, since).toArray()
    const counts = "count(distinct visitor) visitors, count(distinct case when clicks>0 then visitor end) downloads, coalesce(sum(clicks),0) clicks"
    const result = {
      now, since, unit, ...query(counts)[0],
      live: this.sql.exec("SELECT count(distinct visitor) n FROM visits WHERE seen>?",now-60000).one().n,
      series: query(`slot/${unit}*${unit} t, ${counts}`, "GROUP BY t ORDER BY t")
    }
    for (const key of ["source","country","device"]) {
      result[key] = query(`${key} label, count(distinct visitor) n`, "GROUP BY label ORDER BY n DESC,label LIMIT 8")
    }
    return result
  }
}

export default {
  async fetch(request, env) {
    const url = new URL(request.url)
    const local = url.hostname === "127.0.0.1" || url.hostname === "localhost"
    const key = request.headers.get("CF-Connecting-IP") || "local"
    if (!(await env.LIMIT.limit({key})).success) return empty(429)
    const store = env.STORE.getByName("lyricist")
    if (url.pathname === "/event" && request.method === "POST") {
      const origin = request.headers.get("Origin")
      if (origin !== (local ? "http://127.0.0.1:18438" : "https://saarthurr.github.io")) return empty(403)
      const ua = request.headers.get("User-Agent") || ""
      if (/bot|spider|crawler|preview/i.test(ua)) return empty(204)
      if (!(Number(request.headers.get("Content-Length") ?? Infinity) <= 512)) return empty(413)
      const data = await request.json().catch(()=>null)
      if (typeof data?.id !== "string" || !/^[a-f0-9]{8}(-[a-f0-9]{4}){3}-[a-f0-9]{12}$/.test(data.id)
        || !["visit","click"].includes(data.type)) return empty(400)
      const source = typeof data.source === "string" && /^[a-z0-9.-]{1,100}$/.test(data.source) ? data.source : "Direct"
      const country = request.cf?.country || "XX"
      const device = /iPad|Tablet|Android(?!.*Mobile)/i.test(ua) ? "Tablet" : /Mobile|iPhone/i.test(ua) ? "Phone" : "Desktop"
      await store.record(data.id, Number(data.type === "click"), source, country, device)
      return empty(204)
    }
    if (request.method !== "GET" || !["/","/stats"].includes(url.pathname)) return empty(404)
    if (!env.PASSWORD) return empty(503)
    const expected = new TextEncoder().encode("Basic "+btoa("lyricist:"+env.PASSWORD))
    const supplied = new TextEncoder().encode(request.headers.get("Authorization") || "")
    if (expected.length !== supplied.length || !timingSafeEqual(expected,supplied))
      return new Response(null,{status:401,headers:{"WWW-Authenticate":'Basic realm="Lyricist"'}})
    const headers = {"Cache-Control":"private, no-store","X-Frame-Options":"DENY","Referrer-Policy":"no-referrer",
      "Content-Security-Policy":"default-src 'self'; style-src 'unsafe-inline'; script-src 'unsafe-inline'; base-uri 'none'; frame-ancestors 'none'"}
    if (url.pathname === "/") return new Response(page,{headers:{...headers,"Content-Type":"text/html; charset=utf-8"}})
    const range = url.searchParams.get("range")
    if (!["1","7","30","all"].includes(range)) return empty(400)
    return Response.json(await store.report(range),{headers})
  }
}
