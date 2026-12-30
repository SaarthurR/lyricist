/* Lyricist in the page: the app's own glow and background shaders (MusicGlow.metal, MulticolorGradientShader.metal),
 * beat follower (GlowMotion.swift) and settings, ported to the web. The glow comes from AppleIntelligenceGlowEffect
 * (MIT, Jacob Mobin) and the background from RandomPathAnimation (Alexey Vorobyov): see licenses/.
 * The words come from LRCLIB while the page runs, like in the app. */
const ALBUMS={
  nitrous:{name:"NITROUS",page:"https://music.apple.com/us/album/nitrous/6844289979",songs:[["CENTERSTAGE (feat. Roy Blair)",135],["VOGUE (feat. Tame Impala & FKA Twigs)",188],["$100,000,000",147],["NEW LIFE (feat. ye.)",232],["MSG (feat. SZA)",160],["Are You In Love?",191],["DONCHELLA",172],["Headache",129],["Crème Brûlée (feat. YoungBoy Never Broke Again)",146],["Party With The Boys",155],["2 MUCH $ (feat. THE-DREAM)",186],["SURREAL (feat. SAILORR)",146],["Company Pt. 4 (feat. USHER)",151],["Let's Get Back",126],["War Hero",158],["Leave This Moment (feat. Malcolm Todd)",165]]},
  hardstone:{name:"HARDSTONE PSYCHO",page:"https://music.apple.com/us/album/hardstone-psycho/1754428698",songs:[["KRYPTONITE",182],["TORE UP",127],["BROTHER STONE (FEAT. KODAK BLACK)",203],["ATTITUDE (FEAT. CHARLIE WILSON & CASH COBAIN)",161],["BANDIT",148],["GLOCK",229],["ICE AGE (FEAT. TRAVIS SCOTT)",218],["4X4",203],["PURPLE RAIN (FEAT. FUTURE & METRO BOOMIN)",208],["NEW DROP",217],["BACKSTREETS (FEAT. TEEZO TOUCHDOWN)",198],["DEEP IN THE WATER",170],["INSIDE (FEAT. TRAVIS SCOTT)",250],["5 TO 10",194],["LAST LAUGH",241],["HARDSTONE NATIONAL ANTHEM",161],["ROCKSTAR GIRL",178],["LOVE IS A DRUG",188],["DONNY DARKO (FEAT. LIL UZI VERT)",117],["GEEKED UP (FEAT. YEAT)",158]]},
  sos:{name:"SOS",page:"https://music.apple.com/us/album/sos/1658650093",songs:[["SOS",118],["Kill Bill",154],["Seek & Destroy",204],["Low",181],["Love Language",184],["Blind",151],["Used (feat. Don Toliver)",147],["Snooze",202],["Notice Me",161],["Gone Girl",244],["Smoking on my Ex Pack",84],["Ghost in the Machine (feat. Phoebe Bridgers)",219],["F2F",185],["Nobody Gets Me",181],["Conceited",151],["Special",159],["Too Late",164],["Far",181],["Shirt",182],["Open Arms (feat. Travis Scott)",240],["I Hate U",174],["Good Days",278],["Forgiveless (feat. Ol' Dirty Bastard)",142]]},
};
const SONGS=[{
  name:"War Hero",artist:"Don Toliver",cover:"cover.jpg",album:ALBUMS.nitrous,
  sound:"https://audio-ssl.itunes.apple.com/itunes-assets/AudioPreview211/v4/1a/95/19/1a9519ee-ec6f-2088-6fe6-72e0222425f8/mzaf_777088622828087552.plus.aac.p.m4a",  // empty = silent, no Sound button
  page:"https://music.apple.com/us/album/war-hero/6844289979?i=6844290383",
  words:"https://lrclib.net/api/get/41963218",
  from:6.5,length:30,  // where the preview starts in the song, and how long it is
  // When each word starts in the preview, by line.
  times:[[.5,.94,1.12,1.42,2.08,2.56,2.74],[3.96,5.28,6.48],[7.4,7.8,7.94,8.26,8.82,9.46,9.64],[10.78,12.26],[25.3,25.9,26.5,26.9,27.2,27.68,28.26,28.48,28.68,28.88]],
  // What the app's analyzer hears, 30 times a second: kicks, and how big the sound wave is.
  beat:Uint8Array.from(atob("AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAD9/////7TYhjt1SwBELgAAAAAAABwABgBLKQAEAAAtGAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAP///////9n/t8yOi4AVVgAWAAAAAAAAAAAAAAAAAAAAAAAAAAAA/////////532w0uhgApDRgAAAAADAAB1VwAAAAA/JwAkCQAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAADr/////////5uPLfZ4XVAAiAAAAAAAAAAAAAAAAAAAAAAAAAAAAAP///////+L/4HK7jhxaRQAAEwAAJwBbcwBZAAA2GwApGgAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAABy/////////9zzcLJFfCkyLAAAAAAAAAAAAAAAAAAAAAAAAAAAAAD/////////2IrToDOEdQAWLAAADzcAPgBmNgAtHQA5HgAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA4////////8P/i8Z+ikoAJAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA/////////5ryx2y1lSlYZQAADgAAGAB9SQAAAAAwFwAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAP/////////lpsWxoqYmMgA="),c=>c.charCodeAt(0)),
  swell:Uint8Array.from(atob("BxMcICMoKy0vLy8vLy4vLy8vLzAwMDZrsuP///j3+fLs4tfR9f//////////9OXZ0drx9vn/+/bw7Obf2NPNxLmuo5mRioF4cWt7nKiloJybmJCLhYB+iI6Um6Gjop6blpGKi6KrqKy0tbOuqKSemJGJgXpya2ReWFJNR0trjau1tK+pop2cmJGQnaWjoaKioaWinJaOhn95dG5oYVtVUEpFRV11h5WgpKSjoZ+blZKYpbCxsLCwr6ymoJ2al5ORjYZ/d3SDjY+NiYaLoqeloZuWkYyFfnl0bWhkYV1aZ2tpZmJeXYCdq6yopqekoJyWkKOysrGurKuoo5yVkI2On6+9w8fFwb+8urmzq6KcmJONiIWCgH98eX+Tqrm8tKqmoZmPhoGDlaakp6avwMG9ta2qsbrBvrm0sK6trKuoo56XjoV9eXl0bWdhW1hndIKVnJ2hnJWQjo2Kh4uNioiIiYqIhoWBfXp1b2hiXVhUUFJWXnB7enl3dXRycG5sa2djZGZmZGJhZW5zcnBub3Fva2dgWlZSTUhnrMTg+f////////////////728fXv5+Xi4N7c2NTRzsrHw7+6ta+mmYyAdWtiWlJLRT86NzUxLSklIyYkIB4bHElcaHeIkJmboaChoaCgn52al5SVkYR5b2ZdVU5HQTw3Mi4qJiMgMlZhb4GNlpygoqOjo6KhoJ6bmJuqpaKjpqetrqyrqainpqOhnZqWjYJ3bWRbU0xGQDs2MS8tKSYjIB4gHhsZFx5KWWN2gY2Sl5mbnJybm5mXlJGNjoh8cmhfV1BJQz04My8rJyQhHjpZYHKAi5OYm5yenp2dnJqYlZKWoJuZnJ6gqaqpqKalpKKgnZqWk4p/dGphWVFLRD45NDAwLSkmIyAeIB0bGRciS1didICKkZaXmZmamZmXlJKOjIuEeG5lXFVOR0E7NjIuKiYjIB09VmBwfomQlZiampqampmXlZKOlZ2Zl5qcoKampKOioaCfnZqXlJCGe3BnXlZPSEI9NzMvNTg3My8sLSsoJCEeLlZjdH+JkJWVmJiZmJudnZyalpWXjYF3bWReXFlUTUdEQj05NTMxU2hyfoyVm5+hoKGhoJ+fnpuXlJyjn6Cfn6GqqqmopqWlo6CdmpWRi4F4bmhlYlxVTkdBPUdHRUQ/O0JIRUE8N0ZiaHB9g4uQlZaVlJOTlJU="),c=>c.charCodeAt(0)),
  colors:[0xb3a6a4,0x7c7a70,0x43403f,0x8e8a85,0x5d5452],glow:[0xfffcfb,0xedebea,0xdbd9d8,0xcccac9],
  paper:"#f4f4f3",  // the page around the app
},{
  name:"DEEP IN THE WATER",artist:"Don Toliver",cover:"deep-in-the-water.jpg",album:ALBUMS.hardstone,
  sound:"https://audio-ssl.itunes.apple.com/itunes-assets/AudioPreview211/v4/a3/e6/2a/a3e62a65-1bb5-b532-0282-efe810eec627/mzaf_2654581955484214953.plus.aac.p.m4a",
  page:"https://music.apple.com/us/album/deep-in-the-water/1754428698?i=1754430017",
  words:"https://lrclib.net/api/get/9922679",
  from:14.9,length:30,
  times:[[.81,.98,1.24,1.34,1.76,2.24,2.4,2.6,2.84,3.08,3.26,3.5],[4.75,4.92,5.1,5.22,5.66,6.08,6.24,6.58,6.74],[8.45,8.66,9.0,9.1,9.5,9.9,10.14,10.36,10.56,10.8,11.1],[12.33,12.59,12.84,12.98,13.58,13.72,13.96],[15.38,15.61,15.84,16.42,17.0,17.58],[17.94,18.22,18.52,18.84,19.3,19.6,19.76],[21.19,21.43,21.91,22.15,22.45,22.63,22.87],[25.03,25.16,25.66,26.5]],
  beat:Uint8Array.from(atob("////////xtA4rDWDH1JPAgAAHCsAAAAAAAAAAAAAAAAAAAEAAAAAAAAAAAAAAAAAAAAAAAD//76HqcenF8N5gW1bbQCXb106KyEAAAAAEy8iAAAAKUEtAAAvMiIAAAAAAAAAAAAAAAAAAAAADwAAAAAAAAAAAH3//5l2wbxhAAAAAAAA/////zAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAspQzkiAAAAHyIeBhYAACwuIxIOBwArCC8sHxcAAAABAAAAAAAAAAAAAAAAAAAAAAAAAAAXHBEGCgAAAAsACAAA////tzYAAAAAAAAAAAAA///uroAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAYkHhIBAAAhECUdCgAAABoNAAAAAAAUDwAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAALYYB4Zi0tIwAAAAAAAMr////VfgAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAZEQbFRYlABUvDw8ABwAAAwoAAgoIAAAYAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAK0QsHAApCxsAAA4ACgBWAB8AFxQkHgAwACUAAAAAEQAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAADXiyVxlhIACWoU9XRdTQESAbldCMRQAAAAAGTEtAAAkOSQDAAAlODMAAAAAAAAAAAAAAAAAAAALAAAAAAAAAAAAAP//pFymq6EAAAAAAAAA/////wAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAACRQUD4bAgArJywBHRcAADc5LhgUDQAzNDYAKiMAAAAPAAAAAAAAAAAAAAAAAAAAAAAAAAoFJRwVAAAACREAAQD////gsAAAAAAAAAAAAAD///+z0QAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAADSkpHQsAAAo0NyoTDwAAHw4SAAAAAAAfEQAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAABQboyJcTQfAAAAAAAAAP////+4AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAXaUgbFyUSADYaGQoACAABCwIIAQsAACEAAAAAAAAAAAA="),c=>c.charCodeAt(0)),
  swell:Uint8Array.from(atob("FWuy4//////////////////////////////////78+/s6ujl4dvW0MrMz8/NysS9tKuimo+Li4qHg397e5KfoaGfnJaVl5eWlJORlZucm5iVkpGRkZCNjo+Wm5yenZmXlpeWkoyHgHt7eXh6enp5dXFsaWRdV1RibnJ+hYmSjomDe3Nqotj+//////ju4NTIu6+knpiUkIyHgH14cWxsbW1vcnFvbGdjXVhYV1lXVVJRUFBOTkxKSEdIS0xNTUxRX2NoaWhueHl5eHd1c3iAf3x6eXd3dXNwbWlkYmhmY2praWdnY19kZWBrseP/////9OXYx7eqnZGf1O////3r2s2/s6iflIqEf3l0b2tlYV1YV1lZWFZWUk1IREE9Pz88OTYyLzk/RkpJSEVFQj88Ojg2NDc9Pj06ODY+Pz47ODUzMS8uLCwrKi81NDMyMC0qLCwqLTQyMjAuLC0sKSYjIycnJygnLS4rKSckIDd9nrnEvq+im5KKgnpxaGJeWldTUExKSEVDR0hJSlBOSkZBPjs3NjQzMCwpKzc7PT49PTw8QEZFQ0A+PD0+PTw6OTs8Pj8+Pj08Oz4+P0A/Pj07OTg1Mi8sKikpKSwsLTI2Nzc4NzQ2Ozs6Ojs7PDw8PDs6ODU0Njg5Ojo7Ozs6Ojk4NzY0MzEvLS0wMjIxMC4rKCUiHxwaGhsiLzU4ODYyMDAwLy0sKyotLy8vLi4tNj4/QUBCQkJBRU5UWFlaWFZTUU5LSEhKSUhGQ0ZFQ0JAPj06NjIwLy0sLTM+P0RGQ0BGR0VFQ0FLgp+2xcK3q6OYjIR8c2tkXlhTTklEQD05NTIvLCkrKickIR8dIS01NDIuKyclJCMiISAfHiMqMjg4NjU9SU9PTk1QUU5NTk9RU1laWVdWVlVVVlZSTklFSEpIR0hGQkVKSU5ZXF19tMzh5N/SxLqwpp2VjYepxdLW18/As6eckomBeXJqY1xWUEtIRUI+OjczLy4rJyQhHhwbHh0cHBsaGBcWFRUXHiQsKyopKCgnJicsMTU2NTtAPjo3NjQyMC0rKCYlIyQmJycmJCIkJyUjKCclIyEeHBoYFhQTExQVFRUYHx0aGBYUE1GInri4rp+WjYJ4b2dgWVNOSUQ/Ozc2MzAuKykmJSYjIiQkIyEiJiYqKSclLC4tLCsrKikpLC4tLSwsLC0tKyopLTUzMS4="),c=>c.charCodeAt(0)),
  colors:[0xa37a2d,0x235b63,0xa6b2b9,0x8b9b9b,0x6c8686,0x507679,0x003947,0x081819],glow:[0x0e2f3b,0x5b7478,0x565137,0xa07b41],
  paper:"#d3e4e7",
},{
  name:"BANDIT",artist:"Don Toliver",cover:"bandit.jpg",album:ALBUMS.hardstone,
  sound:"https://audio-ssl.itunes.apple.com/itunes-assets/AudioPreview211/v4/ff/d0/f2/ffd0f28b-7ac2-39d4-80a4-1d837b786f43/mzaf_2623561114685478443.plus.aac.p.m4a",
  page:"https://music.apple.com/us/album/bandit/1754428698?i=1754429229",
  words:"https://lrclib.net/api/get/6307999",
  from:14.25,length:30,
  times:[[2.91,3.18,3.42,3.8,4.16],[4.56,4.68,4.8,5.3,5.54,5.72,6.0],[6.38,7.24,7.51,7.79],[8.06,8.44,8.62,8.88,9.23,9.57],[9.92,10.15,10.38,10.67,10.96,11.14,11.44],[11.84,12.06,12.29,12.51,12.74,12.96,13.14,13.37],[13.64,13.96,14.12,14.28,14.42,14.54,14.87,15.21],[15.54,15.84,15.96,16.14,16.28,16.52,16.77,17.01],[17.27,17.44,17.61,17.78,18.1,18.28,18.52,18.64,18.86],[19.18,19.37,19.57,19.76,19.96,20.1,20.52],[20.93,21.19,21.44,21.7,21.82,21.92,22.16,22.37,22.59],[22.8,22.98,23.16,23.34,23.62,24.04],[24.89,25.06,25.16,25.36,25.54,25.88,26.06,26.32],[26.65,26.94,27.12,27.36,27.61,27.87],[28.14,28.72,28.84,29.08,29.22,29.32,29.66]],
  beat:Uint8Array.from(atob("tndPin+BLD5DAHP//3gAAAAAAAAAAAAA////wHBuNy0ACS4ACgAAAAAAAAAAk5xwGjEADwAAAAAAAAAAAAAAAAAArjZzPAAWNwAAAAAJAABuFTwAGgAIAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA/////////21viTJjLxAAAAAAAAAAxapYRnWAAAAABQAAAAAAAAAAAAAAt5YeaF0IAAAVFAAAAABtPw0mBBUAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA///////1spiIMHpGNhwAAAAAAAAA3amdiGFJBwAAAAAAAAAAAAAAAAAAvIYjZ1UAFAAAAAAAAACENUcAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA////////K84Aeejw6MQAAAAAAAAAA/IqBU3MXAAAJAAAAAAAAAAAAAACBu2kXNVITAAAoBgAAAGpNTi0AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAD//////9ruiWKhbVQ5ARsAAAAAAAB01qJhlSVgAAAAAAAAAAAAAAAAAADgi3iJIAAgFwAAAAAAAGg9AAAAABEAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAD/////8//2c2lwS1MSGAAAAAAAAAD/vGKOF2kAAAAAAAAAAAAAAAAAAADdl0caUzsAAAANDwAAAGFOAAEAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAD////////ToIGhfkNhIx4CAAAAAADsnptKfREqAAAAAAAAAAAAAAAAAADoi2QkYAkKEgAAAAAAAFMOTAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAD//////brmVj5cIEIJAAAAAAAAAAD7wHeQVVoAAAAAAAAAAAAAAAAAAI7VlhUhUFUAAAARAAAAMGhWAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA="),c=>c.charCodeAt(0)),
  swell:Uint8Array.from(atob("Cjlkjqi8uri3xvH////////////////////////////////////////////////////////58+zm39jRycG5squlsLm6uri3trSxr6yqp6StsbCysK+tqqekoJ2ZlpGNiIN9eHRwa2ZhXFZTUlBLR0M+Ojg0MS0qJiQiIB8eGxkXFRMSEA8NMF96h4+XlpeXlJKQjYqFgn14dXFugI2Uk5aYl5aVkpCMioeEgHx3c21uiZKXnJ2dm5qamZeTkZSlp6uqqaimo6GdmpaSjYmFgHx2cW1pZWFcVlBOTUlFQj46NjMwLSomIyAgHhwaGBYVFBMSExIQO15ygomJiouKiIWDgX59eXZybmtrg46VmZuamZiVk4+NiYaCf3p2cWxxh42TlpaWlJORkI6LiIyYnaCfnZuZl5SRjoqHhIB9eHRvamZiXlhTTUpIR0I9OTQwLSonJSIfHBsaGBYUEhEQDg0MCwoUSGV8iIiLjIyLiYeFgYB+e3dybmpviI6RlJSTkpGPjIqGg4B9eXZxbGd0iI6TlZSUkpKRkI6LiZKfo6SjoqGem5mWk4+NioeCfXh1cWtlYFpUTklEPjk0MCwoJSIfHBoYFhQSEA8ODQwSERAODQwdT26Bh4qMi4uJh4WDgX58eHNva2dyho2UlpuamZeUkY6Lh4SAfHhzbml8j5ecnJubmpiWlJKRj5qgoJ+dnJqZl5WSjouGgn15dXNva2VhXFZQSkhLSERAOzg0MS0qJiMgHh0bGRcVExIREA4NDAssXXeEioyNjYyKiIWEgX99eXZyb2p9kJmboJ+enJqXlZGOioeDfnp0b2yJl5yeoaGgnp2cm5eTk6SprKqopqSgnpqXk5CMiYWAe3VxbGhjXVdSTUxLR0I/OjUxLionJCEeHBkXFRMSEA8NDAsLCgo1W3B+hIaIh4eFhIJ/fHl2c3Buamd6io+VlpaVlJKPjIqHhIF9enZxa26JlJmdnp6dm5mYlZKPkZ+kpKSioJ6bmJWSjouIhIB7dnJuamVhXFZQTExNSkdEQj04NTEuKiclJCMgHRsZFxUTERAODRNEZX2IjI6NjYuJiIWDgX17dnJva2+Ikp2goqGgnpuXlJGNioaBfHZxa3SRmJyfo6OioJ6dmpeTmqiqqqimpKGenJiVkY6LhoF8eHRwa2VgW1VPTUtJR0VDQT46NTEtKiclIyE="),c=>c.charCodeAt(0)),
  colors:[0x6f4415,0x231600,0xc4b9a8,0xae9d8b,0x976d42,0x835c30,0x7a2e00,0x512c00],glow:[0x7a583b,0x9d7a5a,0x5f1a07,0xf7ecde],
  paper:"#f0dfcb",
},{
  name:"Kill Bill",artist:"SZA",cover:"sos.jpg",album:ALBUMS.sos,video:"sos.mp4",
  sound:"https://audio-ssl.itunes.apple.com/itunes-assets/AudioPreview221/v4/b7/53/eb/b753ebcf-0425-c27e-f008-69ad8708fd1a/mzaf_10828589607655945282.plus.aac.p.m4a",
  page:"https://music.apple.com/us/album/kill-bill/1658650093?i=1658650488",
  words:"https://lrclib.net/api/get/7233154",
  from:48.2,length:30,
  times:[[1.46,2.08,2.88,3.22,3.72,4.26],[6.19,6.9,7.08,7.24,7.5,7.77,8.05,8.17,8.44],[8.87,9.26,9.46,9.62,9.84,9.98,10.1,10.3,10.58,11.04],[11.59,11.71,11.84,12.1,12.38,12.66,12.94,13.22,13.36],[13.64,13.9,14.16,14.34,14.58,14.86,15.04,15.24,15.45,15.65,15.86,16.02,16.32,16.56],[17.0,17.54,17.7,17.86,18.02],[18.51,18.88,19.06,19.22,19.36,19.74,19.94,20.2,20.32,20.7],[21.29,21.6,21.82,21.96,22.37,22.78,23.09,23.39],[23.71,24.26,24.67,25.07,25.48,25.66,25.84,26.07,26.3,26.42],[26.82,26.94,27.1,28.0,28.32,28.5],[29.1,29.7,29.82,29.84,29.85,29.87,29.88,29.9,29.91,29.93,29.94,29.96,29.97,29.99]],
  beat:Uint8Array.from(atob("UBoaGSVa///EPx4AAAAAAAD//+sAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAD//+EAAAAAAAAAF///qSwAAAAAAAD///AAAAAAAAAAAAAAAAAAAAAAAACaVC8AAAAAAAD///9MAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAD///8AAAAAAAAA1v//kgAAAAAAAAD///8AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAADj////6QAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAD///83AAAAAAAAAAAAAAAAAAAAAGP///+UAAAAAAAAAAAAAAAAAAAAABUHAAAAAAAAAAAAAAAAAAAAAAAA////MAAAAAAAAAAAAAAAAAAAAAD///+4AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAytWSjWM8XWODZQD///8AAAAAAAAAAAAAAAAAAAAAAA/////8///jAAAAAAAAAAAAAAAAAFNSGREVAAAAAAAAAwAAAAAAAAAAAB5TJhoaERQMAA0AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA///qv6GRnKSGYFszDykZAAAAAAAAAAAAAAAAAAAAAAAAAAAA/////6a0/5MAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAB0hkUmBAAAAAAAADEkEgAGAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAJD///MQAAAAAAAA//+LkgAA//9AawAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAP////8AAAAAAAAAAAAAbCwOBwIAAB0TAAD//+vIAAAAAAAA/3z+1QAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAALKGSC1KMBwPAgkPAQEBAAAAAAAASWCLTEY8NzIfEgADAgAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA="),c=>c.charCodeAt(0)),
  swell:Uint8Array.from(atob("GWmsyNTS0Pj///////////z///////////////////////738e/s5NvSw7Okl4yQydnRxbamoJWKjMPj5ODa083GvrfM3N7YzsO3qZuOjImGgn10a2JZUk1aZmZjXldQSUR2qb25tbCtqaWjoZ6bmZaQiH5zamx1dHJvbWtoZWN1qa+mnJCKhHtydKjMzsjCvLawq6e0xca+tKidkIV8fXx5eXZxa2dkYV9dW1lUTUxKRD9ZiqKjoJSKf3ZtZF1WT0lDPjk0MC0qKCUjIR8dHBsaGhkXFhQTEhEPFyssKigmIyEgIB4cHBoZFxUTEhIRExUWGxsbGhcVFBIUGyAhIR8dGxlCfJKPhntxaGBYUEpDPjk0MCwqJzRrjZOOgndtZFxUUlBOS0dDPzs3ND5CQD47Ojo5ODY0MC4tKigmJCIpX42hnZaPh4B4c3d0cW5raGZhWVWApa2sopWKgHduZmFbVU5IQz89Ojg2NDEuLCsqKCc4QT47NzQxLisoLzw5NDAsKCUiHxwaGRcVExIQDw4NDQ0QDw0MDAsLGCwyMi8tLCooJSJXjqunnZKJgXlzbmlkXldQSkQ+OTtwk52dpcjRyr6zqaCYjoN5cGZeW2NmZGBcWlVQTElMTk5NT11ZVk9KT1hgX1tXU1FPTEpIRUI9ODMvLCkmJCEfHhwaGRcVExEQDw0MCwoJCAgHBgYGBwcJCAgKDxUVFBMREA8OHzQ3NjQyLywpJSMgHhsZFxUTEhAPDg0MCwsLCwsKCQoLCgkINHyYq7TF2NfLvbGmm4+FfXVuZl5XUUxHQj47NjEuKickIR4hLS4tKykoJyQhMTo8PT09Ozg0MS4rJyQiIB0bGRcWFRsjJicnJyUkKzIxMC8tOEhDQWCRqq2pn5WLgXhxnLm+vLKqxNHNzMS4raOZjoZ+dm9qZV9YUk1HQj04Q05LRkM+OTQvKygkIR4cGUCAkY+GfXRrYlpSS0VAQkI/PDk3MzAsKDNom6mooZaMgnlzjJCSlo+GfXNqYV1cWldTT0tHQz48Ozc1MS4rJyQhKENVVVNSV1xhYF1bWldTTkdBPDcyNEJFQ0JGSEdFRENBPzw3My8sKigmJCMiIB4bGRcVExEQDw0MCwoNFBkYFxUTFBwcGhskJCEfHBoZHR0bHB8eIiQiIB4bGRcVExEQDg0MCwoRGRkYFhUYGxocICE="),c=>c.charCodeAt(0)),
  colors:[0xa25429,0x001c35,0xa1afbe,0x5b85aa,0x296694,0x005282,0x004b6f,0x003a57],glow:[0x345c7d,0x133959,0x031933,0x8a99a8],
  paper:"#c6d8f1",
}];
const FRAG=`#version 300 es
precision highp float;precision highp int;
uniform vec2 size;uniform float t,amount,reach,beat,react,on;uniform float share,halo,flows,trail[64];uniform int style,tile;uniform vec2 at[8];uniform vec3 back[8],col[4];out vec4 o;
vec3 grad(ivec3 c){uvec3 v=uvec3(c)*uvec3(1597334673u,3812015801u,2798796415u);uint h=(v.x^v.y^v.z)*1597334673u;uvec3 n=h*uvec3(1597334673u,3812015801u,2798796415u);return normalize(vec3(n>>8)/8388608.-1.+.0001);}
float flow(vec2 p,float t){vec3 x=mat3(0.,.8,.6,-.8,.36,-.48,-.6,-.48,.64)*vec3(p,t);vec3 c=floor(x),f=x-c;ivec3 i=ivec3(c);vec3 w=f*f*f*(f*(f*6.-15.)+10.);float v[8];
 for(int k=0;k<8;++k){ivec3 q=ivec3(k&1,(k>>1)&1,k>>2);v[k]=dot(grad(i+q),f-vec3(q));}
 return 1.6*mix(mix(mix(v[0],v[1],w.x),mix(v[2],v[3],w.x),w.y),mix(mix(v[4],v[5],w.x),mix(v[6],v[7],w.x),w.y),w.z);}
float patch01(vec2 p,float t){return clamp(.5+.62*flow(p,t),0.,1.);}
float cloud(vec2 p,float t){return patch01(p,t)*.55+patch01(p*2.1+7.,t*2.1)*.28+patch01(p*4.3+3.,t*4.3)*.17;}
vec2 hash(vec3 p){p=fract(p*vec3(443.897,441.423,.0973));p+=dot(p,p.yzx+19.19);return fract((p.xx+p.yz)*p.zy);}
vec3 room(vec2 px){vec2 n=hash(vec3(px/size.x,0));vec2 uv=(px+sin(n*6.28318)*2.)/size.x;vec3 c=vec3(0);float s=0.;
 for(int i=0;i<8;i++){float k=1./(.002+pow(distance(uv,at[i]*vec2(1,size.y/size.x)),2.5));c+=back[i]*k;s+=k;}return c/s;}
float flowing(vec2 p,vec2 z){float w=z.x*.5,up=z.y-p.y,a=min(length(vec2(p.x-w,.07))-.03,w);vec3 l=vec3(a,w+up,w+z.y+w-a)/(2.*w+z.y)*62.,n=exp(-vec3(up,min(p.x,z.x-p.x),p.y)/.05);float s=0.;
 for(int i=0;i<3;++i){int k=int(clamp(l[i],0.,62.));s+=n[i]*mix(trail[k],trail[k+1],clamp(l[i]-float(k),0.,1.));}return s/max(n.x+n.y+n.z,1e-6);}
vec4 glow(vec2 px,int style){vec2 z=size/size.y,p=px/size.y;float R=max(reach,.05),hit=flows>.001?mix(beat,flowing(p,z),flows):beat;vec2 e=min(p,z-p);float bl=.05*R,h=clamp(.5+.5*(e.y-e.x)/bl,0.,1.);
 float d=max(mix(e.y,e.x,h)-bl*h*(1.-h),0.)/R,push=hit*(.4+1.2*react),a=0.;vec3 lights=vec3(0);
 if(style==1){for(int i=0;i<3;++i){float f=float(i);float c=.025+(.05+.09*push)*pow(patch01(p*(3.2+f)+vec2(t*.2,-t*.15)*(f+1.),t*.28+f*9.),1.6)*2.;a+=.3*(1.-smoothstep(c*.55,c,d))+.35*exp(-pow((d-c*.72)/(.008+.004*f),2.));}}
 else if(style==2){float b=smoothstep(.3,.75,patch01(p*2.6+4.,t*.25)),s=smoothstep(.45,.85,patch01(p*4.4+20.,t*.38));float q=.02+(.12+.09*push)*b+.05*s;a=(.3+.6*max(b,s))*exp(-pow(d/q,1.6))+.35*b*exp(-pow((d-q*.8)/.022,2.));}
 else if(style==3){for(int i=0;i<3;++i){float f=float(i);float y=.022+.05*patch01(p*(2.6+f*.7),t*.32+f*5.)*(1.+1.3*push);float w=.0035+.005*patch01(p*3.,t*.6+f);a+=.65*exp(-pow((d-y)/w,2.))+.18*exp(-abs(d-y)/.028);}}
 else if(style==4){vec2 q=p*3.5;float c=cloud(q+2.2*vec2(cloud(q,t*.34),cloud(q+5.,t*.2)),t*.2);a=1.15*smoothstep(.25,.85,c+.42-d/(.15+.13*push))*exp(-d*5.);}
 else if(style==5){vec2 m=z*.5;float T=0.,S=0.;for(int i=0;i<9;++i){float f=float(i);float r=f*.698+t*.12*(i%2==0?1.:-1.)+.05*sin(t*.4+f*2.3);vec2 w=vec2(cos(r),sin(r));vec2 s=m+w*min(m.x/max(abs(w.x),.001),m.y/max(abs(w.y),.001));
  float u=(.13+.09*sin(t*.6+f*1.9))*(1.+.55*mix(beat,flowing(s,z),flows)*(.4+1.2*react))*(.25+.75*R);float g=exp(-pow(distance(p,s)/u,2.)),k=pow(g,.25);T+=g;S+=k;lights+=col[i%4]*k;}lights/=max(S,.001);a=.95*(1.-exp(-1.5*T));}
 else if(style==6){float m=flow(p*1.1+9.,t*.16);vec2 f=exp(-pow(e/((.05+.4*R)*(1.+.6*m)),vec2(1.3)));a=(.85+.35*m)*(1.-(1.-f.x)*(1.-f.y));}
 else{vec2 b=.1*vec2(flow(p*1.7+3.,t*.11),flow(p*1.7+17.,t*.13));float w=flow((p+b)*2.3+t*vec2(.132,-.096),t*.226),n=flow((p-b)*4.7+t*vec2(-.181,.141)+31.,t*.306);
  float s=smoothstep(-.55,.75,w+.45*n),H=.02+(.085+.09*hit)*s+.03*(.5+.5*n),m=.078+.045*hit;H=(m+(H-m)*.55)*(1.+1.1*react*hit);s=mix(.5,s,.55);a=(.4+.6*s)*exp(-pow(d/H,1.7))+.28*s*exp(-pow(d/(H*1.8),2.));}
 a=min(a,.92)*min(amount*(style==6?1.:mix(1.,.45+1.9*hit,react)),1.)*on;
 vec2 r=p-z*.5;float an=atan(r.y,r.x)-t*.25+1.2*flow(p*1.3+50.,t*.09);vec3 c=vec3(0);float s=0.;for(int i=0;i<4;++i){float w=pow(.5+.5*cos(an-float(i)*1.571),3.)+.02;c+=col[i]*w;s+=w;}
 c=style==5?lights:c/s;c/=max(.3,max(c.r,max(c.g,c.b)));return vec4(c*a,a);}
void main(){vec2 px=vec2(gl_FragCoord.x,size.y-gl_FragCoord.y);vec3 b;
 if(tile==1){float k=(px.x/size.x+px.y/size.y);b=.55*(k<1.?mix(back[0],back[1],k):mix(back[1],back[2],k-1.));}else b=room(px);
 vec4 g=glow(px,style);if(halo>0.)g=min(g+glow(px,6)*halo,1.);o=vec4((b*(1.-g.a)+g.rgb)*share,share);}`;

const rgb=n=>[n>>16&255,n>>8&255,n&255].map(v=>v/255);
const hsv=([r,g,b])=>{const M=Math.max(r,g,b),d=M-Math.min(r,g,b);const h=!d?0:M===r?((g-b)/d+6)%6:M===g?(b-r)/d+2:(r-g)/d+4;return[h/6,M?d/M:0,M]};
const fromHsv=(h,s,v)=>[5,3,1].map(n=>{const k=(n+(h+2)%1*6)%6;return v-v*s*Math.max(0,Math.min(k,4-k,1))});
const PRESETS=[["Midnight",0x1B2A6B],["Ocean",0x0E6E8C],["Forest",0x1F6B45],["Purple",0x5B2A9D],["Rose",0xA83262],["Ember",0xB0481E],["Graphite",0x3A3A3E],["Black",0]];
const shades=n=>{const[h,s,v]=hsv(rgb(n)),b=Math.min(v,.7);return[[0,1],[.04,.75],[-.04,.6],[.02,.4],[-.02,1.25]].map(([d,l])=>fromHsv(h+d,s,Math.min(b*l,.75)))};
const lit=n=>{const[h,s]=hsv(rgb(n));return[[0,.95],[.05,.8],[-.05,.9],[.02,.55]].map(([d,k])=>fromHsv(h+d,s*k,.95))};
const css=c=>`rgb(${c.map(v=>Math.round(v*255))})`;

function painter(canvas){
  const gl=canvas.getContext("webgl2",{alpha:false,preserveDrawingBuffer:true});if(!gl)return;
  const p=gl.createProgram();
  for(const[type,src]of[[gl.VERTEX_SHADER,"#version 300 es\nin vec2 a;void main(){gl_Position=vec4(a,0,1);}"],[gl.FRAGMENT_SHADER,FRAG]]){
    const s=gl.createShader(type);gl.shaderSource(s,src);gl.compileShader(s);
    if(!gl.getShaderParameter(s,gl.COMPILE_STATUS))throw new Error(gl.getShaderInfoLog(s));gl.attachShader(p,s);
  }
  gl.bindAttribLocation(p,0,"a");gl.linkProgram(p);gl.useProgram(p);gl.bindBuffer(gl.ARRAY_BUFFER,gl.createBuffer());
  gl.bufferData(gl.ARRAY_BUFFER,new Float32Array([-1,-1,3,-1,-1,3]),gl.STATIC_DRAW);gl.enableVertexAttribArray(0);gl.vertexAttribPointer(0,2,gl.FLOAT,false,0,0);gl.enable(gl.BLEND);gl.blendFunc(gl.ONE,gl.ONE);
  const where={},u=n=>where[n]??=gl.getUniformLocation(p,n);
  return v=>{
    gl.viewport(0,0,canvas.width,canvas.height);gl.uniform2f(u("size"),canvas.width,canvas.height);
    for(const k of["t","amount","reach","beat","react","on","halo","flows"])gl.uniform1f(u(k),v[k]);
    gl.uniform1i(u("tile"),v.tile|0);
    gl.uniform1fv(u("trail"),v.trail);gl.uniform2fv(u("at"),v.at.flat());gl.uniform3fv(u("back"),v.back.flat());gl.uniform3fv(u("col"),v.col.flat());
    // One pass per glow, added up by its share: one of them, or two or three while they crossfade.
    gl.clear(gl.COLOR_BUFFER_BIT);v.share.forEach((s,i)=>{if(!s)return;gl.uniform1f(u("share"),s);gl.uniform1i(u("style"),i);gl.drawArrays(gl.TRIANGLES,0,3)});
  };
}

/** GlowMotion.swift: how much of each glow is drawn. A new pick fades in over the old one, also halfway through another fade. */
const only=i=>Array.from({length:7},(_,k)=>+(k===i));
const crossfade=(share,to,dt)=>{const k=1-Math.exp(-dt/.12),s=share.map((v,i)=>v+((i===to)-v)*k);return s[to]>.995?only(to):s};

/** GlowMotion.swift: what Ambient gets instead of a beat. */
const HUSH=.06,pretend=t=>(.5+.32*Math.sin(t*3.1)+.18*Math.sin(t*5.3+1))**2;
const breath=t=>.32+.16*Math.sin(t*.62)+.1*Math.sin(t*.97+1),CALM=.35,mix=(a,b,k)=>a+(b-a)*k;

/** GlowMotion.swift: rises right on the kick, lets go as fast as Snap back says. */
const REST=.2;
function follower(){
  let pulse=0,beat=0,held=0;
  return(hit,reaction,snap,dt)=>{
    const F=.75,near=Math.min(1,snap/F),spike=Math.max(0,(snap-F)/(1-F));
    pulse=Math.max(hit,pulse*Math.exp(-dt/(.11+.72*(1-near))));held+=(pulse-held)*(1-Math.exp(-dt/.05));
    const goal=pulse+(Math.min(1.5,Math.max(0,pulse-held)*2.5)-pulse)*spike,a=.14-.125*reaction,r=.9*Math.pow(.055,near);
    return beat+=(goal-beat)*(1-Math.exp(-dt/(goal>beat?a+(.012-a)*spike:r+(.02-r)*spike)));
  };
}

function Lyricist(stage,{still,onSettings,onToggle,onSong}){
  const make=(html,to)=>{const t=document.createElement("template");t.innerHTML=html.trim();const el=t.content.firstChild;to?.append(el);return el};
  const canvas=make("<canvas aria-hidden=true>",stage),draw=painter(canvas);
  if(!draw){ // no WebGL 2: the film instead
    canvas.replaceWith(make(`<video src=preview.mp4 poster=preview.jpg muted loop playsinline ${still?"":"autoplay"}>`));return{resize(){},calm(){}};
  }
  let track=SONGS[0];
  const FRESH={lyrics:true,cover:true,words:"smooth",size:1,back:-1,drift:20,covers:true,glow:true,way:"beat",move:1.2,pace:1.9,style:0,amount:.49,reach:.25,react:.28,snap:.635};
  const look=Object.defineProperty({...FRESH},"speed",{get(){return this.way==="ambient"?this.move:this.pace},set(v){this[this.way==="ambient"?"move":"pace"]=v}});
  const icon=d=>`<svg viewBox="0 0 24 24" aria-hidden=true>${d}</svg>`;
  const VIEWS={both:["Cover and lyrics",'<rect x=1 y=6.5 width=11 height=11 rx=2.5 /><path d="M16 8h6M16 12h4M16 16h5"/>'],lyrics:["Only lyrics",'<path d="M6 8h12M6 12h8.5M6 16h10.5"/>'],cover:["Only the cover",'<rect x=6.5 y=6.5 width=11 height=11 rx=2.5 />'],name:["Only the name",'<path d="M5.5 12h13" stroke-width=3 />']};
  const LOUD=icon('<path d="M4 9v6h4l5 4V5L8 9zM16.5 9a4 4 0 0 1 0 6M19 6.5a8 8 0 0 1 0 11"/>'),MUTE=icon('<path d="M4 9v6h4l5 4V5L8 9zM17 9.5l5 5M22 9.5l-5 5"/>');
  const MELT=icon('<filter id=melt x=-50% y=-50% width=200% height=200% color-interpolation-filters=sRGB><feGaussianBlur/><feColorMatrix/></filter><path/>'),NEXT='<path d="M2.52 6.65v10.7L11.85 12zM13.85 6.65v10.7L23.17 12z"/>',ROUND='<path d="M10.9 4.58A8 8 0 1 0 16.8 6.1"/><path d="M11 2.7v4l3.1-2z" fill="currentColor" stroke-width="1.2"/>',flip=d=>`<g transform="matrix(-1 0 0 1 24 0)">${d}</g>`,FIFTEEN='<text x="11.92" y="15.35">15</text>';
  const key=(name,cls,d,move="")=>`<button class="ctl ${cls}" aria-label="${name}" data-tip="${name}" data-move="${move}">${d}</button>`;
  const song=make(`<div class=song><div class=side><div class=cover><i><a class=face target=_blank rel=noopener draggable=false data-tip="Open in Apple Music" data-at=inside></a><div class="face back" inert></div></i><span class=swipe aria-hidden=true>Swipe to see the album</span></div><div class=name></div><div class=artist></div><div class=controls><div><div class="slide time"><input class=seek type=range min=0 max=30 step=.01 value=0 aria-label=Position><i></i></div><div class=times><span></span><span></span></div><div class=ends><button class="ctl shuffle" aria-label=Shuffle data-tip=Shuffle aria-pressed=false>${icon('<path d="M3 7h3.2c5 0 6.3 10 11.3 10H21M3 17h3.2c1.9 0 3.2-1.4 4.2-3.2M13.3 10.2C14.3 8.4 15.6 7 17.5 7H21M18.5 4.5L21 7l-2.5 2.5M18.5 14.5L21 17l-2.5 2.5"/>')}</button><div class=keys>${key("Previous","skip",icon(flip(NEXT)),"translateX(-9px)")}${key("Back 15 seconds","jump",icon(`<g>${flip(ROUND)}</g>`+FIFTEEN),"rotate(-360deg)")}<button class="ctl play">${MELT}</button>${key("Forward 15 seconds","jump",icon(`<g>${ROUND}</g>`+FIFTEEN),"rotate(360deg)")}${key("Next","skip",icon(NEXT),"translateX(9px)")}</div><div class="hold volume"><button class=ctl aria-label=Mute></button><div class="tray up"><div><input type=range min=0 max=1 step=.01 aria-label=Volume></div></div></div></div></div></div></div><div class=words></div></div>`,stage);
  const corner=make(`<div class=corner><button class=sound></button><div class="hold views"><button class=ctl></button><div class="tray down"><i></i>${Object.entries(VIEWS).map(([v,[name,d]])=>`<button data-view=${v} aria-label="${name}" data-tip="${name}" data-at=beside>${icon(d)}</button>`).join("")}</div></div><button class=ctl aria-label=Settings data-tip=Settings>${icon('<path d="M4 7h9M19 7h1M4 17h1M11 17h9"/><circle cx="16" cy="7" r="2.5"/><circle cx="8" cy="17" r="2.5"/>')}</button></div>`,stage);
  const[soundButton,views,gear]=corner.children,playButton=song.querySelector(".play"),bar=song.querySelector(".seek"),times=song.querySelectorAll(".times span");

  // MARK: the song. Silent until asked; if the preview can't load or start, a plain clock runs the same 30 seconds.
  for(const s of SONGS)s.audio=Object.assign(new Audio(s.sound),{muted:true,preload:"none",volume:0});
  const CROSS=1.2,fades=SONGS[0].audio.volume===0;let audio=track.audio;  // a player per song, so one fades into the next; phones that lock the volume switch without a fade
  let volume=1,mixed=false;const speaker=song.querySelector(".volume"),knob=speaker.querySelector("input");speaker.hidden=!fades;
  function mingle(dt){
    for(const s of SONGS){
      const on=s===track;if(!playing||(on&&!real()))continue;
      s.level=Math.max(0,Math.min(1,(s.level??0)+(on?dt:-dt)/CROSS));s.audio.volume=Math.sin(s.level*Math.PI/2)*volume**2;
      if(!on&&(!s.level||!fades))s.audio.pause();
    }
  }
  let playing=!still,base=0,stamp=performance.now(),asked=-1e4,sounded=0,gone=false;
  const real=()=>!audio.paused&&audio.readyState>2;
  const time=()=>{const n=performance.now();
    // currentTime moves in steps: run on our own clock and follow it.
    if(playing&&!audio.muted&&!real()&&n-asked<1500)stamp=n; // wait for the sound, or the words would run ahead and jump back
    let t=playing?base+(n-stamp)/1000:base;
    if(playing&&real()){const e=audio.currentTime-t;t+=Math.abs(e)>.25?e:e*.05}
    base=Math.max(0,Math.min(t,track.length));stamp=n;return base};
  const seek=s=>{base=s;stamp=performance.now();try{audio.currentTime=s}catch{}};
  const start=()=>{stamp=performance.now();playing=true;audio.play().catch(()=>{});buttons()};
  const stop=()=>{time();playing=false;for(const s of SONGS)s.audio.pause();buttons()};
  function buttons(){
    for(const film of song.querySelectorAll(".cover video"))playing?film.play().catch(()=>{}):film.pause();
    playButton.setAttribute("aria-label",playing?"Pause":"Play");
    soundButton.innerHTML=(audio.muted?MUTE:LOUD)+"Sound";soundButton.setAttribute("aria-pressed",!audio.muted);
    const loud=audio.muted?0:volume;knob.value=loud;speaker.style.setProperty("--v",loud);speaker.firstElementChild.innerHTML=loud?icon(`<path d="M4 9v6h4l5 4V5L8 9z" fill="currentColor"/><path d="M16.5 9a4 4 0 0 1 0 6"/><path d="M19 6.5a8 8 0 0 1 0 11" opacity="${loud>.5?1:.3}"/>`):MUTE;speaker.firstElementChild.setAttribute("aria-label",loud?"Mute":"Turn the sound on");
  }
  const[drops,[blur,edge]]=[playButton.querySelector("path"),playButton.querySelector("filter").children];let melt=+!playing,melting=0;  // PlayPauseIcon.swift: 0 = pause, 1 = play
  function pour(dt){
    const goal=+!playing;if(melt===goal&&!melting&&drops.hasAttribute("d"))return;
    if(still)melt=goal;else for(let t=dt;t>0;t-=.004){const s=Math.min(t,.004);melting+=(120*(goal-melt)-16.5*melting)*s;melt+=melting*s}
    if(Math.abs(goal-melt)<.002&&Math.abs(melting)<.02){melt=goal;melting=0}
    const wet=Math.max(0,Math.sin(Math.PI*melt)),at=(a,b)=>(a+(b-a)*melt).toFixed(3),tip=Math.max(0,7*(1-melt)),p=3*wet;
    drops.setAttribute("d",`M${at(7,7)} ${at(5,4.5)}L${at(10,13)} ${at(5,8.25)}Q${+at(10,13)+p} 12 ${at(10,13)} ${at(19,15.75)}L${at(7,7)} ${at(19,19.5)}ZM${at(14,13)} ${at(5,8.25)}L${at(17,19)} ${12-tip}L${at(17,19)} ${12+tip}L${at(14,13)} ${at(19,15.75)}Q${+at(14,13)-p} 12 ${at(14,13)} ${at(5,8.25)}Z`);
    const soft=1.3*wet,k=Math.max(1,soft*9);
    drops.style.filter=soft>.05?"url(#melt)":"";blur.setAttribute("stdDeviation",soft);edge.setAttribute("values",`1 0 0 0 0 0 1 0 0 0 0 0 1 0 0 0 0 0 ${k} ${(1-k)/2}`);
  }
  const noSound=()=>{gone=true;soundButton.style.display="none"};for(const s of SONGS)s.audio.addEventListener("error",()=>{s.broken=true;if(s===track)noSound()});
  // The time bar: drag to look, let go to jump.
  let held=false,dragging=false;  // a press glides there, a drag stays under the finger
  const clock=s=>`${Math.floor(s/60)}:${String(Math.floor(s%60)).padStart(2,"0")}`;
  let seen=0;  // where the bar is drawn: it glides to a click, a jump and the start of the next round
  function showTime(t,dt){if(!held)bar.value=t;const v=+bar.value;seen+=(v-seen)*(still?1:1-Math.exp(-dt/(dragging?.025:.12)));bar.parentElement.style.setProperty("--v",(seen/track.length).toFixed(5));times[0].textContent=clock(v);times[1].textContent="−"+clock(track.length-v);bar.setAttribute("aria-valuetext",clock(v))}
  bar.addEventListener("pointerdown",()=>{held=true});bar.addEventListener("pointermove",e=>{if(held&&(e.movementX||e.movementY))dragging=true});bar.onchange=()=>{held=false;seek(Math.min(+bar.value,track.length-.05))};
  for(const n of["pointerup","pointercancel"])addEventListener(n,()=>{held=dragging=false});
  playButton.onclick=()=>playing?stop():start();
  const[previous,back,,forward,next]=song.querySelector(".keys").children,jump=s=>seek(Math.max(0,Math.min(time()+s,track.length-.05)));
  previous.onclick=()=>skip(-1);next.onclick=()=>skip(1);back.onclick=()=>jump(-15);forward.onclick=()=>jump(15);
  if(!still){
    for(const b of[previous,next])b.addEventListener("click",()=>b.firstElementChild.animate([{transform:"none",easing:"cubic-bezier(.4,0,.3,1)"},{transform:b.dataset.move,offset:.36,easing:"cubic-bezier(.4,0,.2,1)"},{transform:"none"}],{duration:720}));
    for(const b of[back,forward])b.addEventListener("click",()=>b.querySelector("g").animate([{transform:"none"},{transform:b.dataset.move}],{duration:500,easing:"cubic-bezier(.3,0,.2,1)"}));
  }
  soundButton.onclick=()=>{const mute=!audio.muted;for(const s of SONGS){s.audio.muted=mute;if(!mute&&s!==track)s.audio.load()}if(!audio.muted){if(!sounded++)seek(0);start()}buttons();onSettings?.()};
  speaker.firstElementChild.onclick=()=>{if(!volume)volume=1;soundButton.onclick()};
  knob.oninput=()=>{const v=+knob.value;if(audio.muted&&v)soundButton.onclick();volume=v;buttons()};
  const mixer=song.querySelector(".shuffle");mixer.onclick=()=>{mixed=!mixed;mixer.setAttribute("aria-pressed",mixed);mixer.dataset.tip=mixed?"Shuffle is on":"Shuffle"};
  document.addEventListener("visibilitychange",()=>{if(!playing)return;if(document.hidden)for(const s of SONGS)s.audio.pause();else{stamp=performance.now();audio.play().catch(()=>{})}});

  // MARK: the words
  // LineFill.swift: a word sweeps in over 250 ms at most, starting just before it is sung. The same code lights the settings pictures.
  function light(spans,starts,t,style){
    spans.forEach((s,k)=>{
      const a=starts[k]-.06,len=style==="smooth"?Math.min((starts[k+1]??a+.4)-a,.25):.12,p=style==="line"||still?1:Math.max(0,Math.min(1,(t-a)/len));
      s.classList.add("fill");s.style.setProperty("--p",style==="word"?1:p.toFixed(3));s.style.opacity=style==="word"?.32+.68*p:1;
    });
  }
  const plain=(spans,opacity="")=>spans.forEach(s=>{s.classList.remove("fill");s.style.opacity=opacity});
  let list,lines=[],now=-2;
  for(const s of SONGS){
    s.list=make("<div inert></div>",song.querySelector(".words"));s.lines=[];
    s.ask=()=>fetch(s.words).then(r=>r.ok?r.json():Promise.reject()).then(d=>{
      const all=[...d.syncedLyrics.matchAll(/\[(\d+):([\d.]+)\] ?(.*)/g)].map(m=>[m[1]*60+ +m[2]-s.from,m[3].trim().replace(/\b(fuck|nigg)\w*/gi,"…")]).filter(l=>l[1]&&l[0]>-1&&l[0]<s.length-.8);
      s.lines=all.map(([at,text],i)=>{
        const parts=text.split(/\s+/),own=s.times[i],from=own?own[0]:at;let n=0;
        const starts=own?.length===parts.length?own:parts.map(w=>{const at=from+n*.06;n+=w.length+1;return at});
        const el=make("<button></button>",s.list);
        const spans=parts.map((w,k)=>{const word=document.createElement("span");word.textContent=w;if(k)el.append(" ");el.append(word);return word});
        el.onclick=()=>{seek(from);if(!playing)start()};
        return{el,from,starts,spans};
      });s.silent=false;if(s===track){showWords();apply()}
    }).catch(()=>{s.silent=true;apply()});
    s.ask();
    new ResizeObserver(()=>place()).observe(s.list);
  }
  const hasWords=()=>look.lyrics&&!track.silent,viewOf=(cover,words)=>cover?words?"both":"cover":words?"lyrics":"name",view=()=>viewOf(look.cover,hasWords());
  views.onclick=e=>{
    const b=e.target.closest("button"),all=Object.keys(VIEWS),to=b.dataset.view??all[(all.indexOf(viewOf(look.cover,look.lyrics))+1)%4];
    look.cover=to==="both"||to==="cover";look.lyrics=to==="both"||to==="lyrics";undo=null;stage.style.setProperty("--move","var(--words)");apply()};
  function showWords(){
    list=track.list;lines=track.lines;now=-2;placed=null;place();
    for(const s of SONGS){s.list.classList.toggle("on",s===track);s.list.inert=s!==track}
  }
  function sing(t){
    let i=-1;while(i+1<lines.length&&lines[i+1].from<=t+.06)i++;
    if(i!==now){now=i;
      lines.forEach((l,j)=>{const d=Math.abs(j-Math.max(i,0));l.el.className=j===i?"on":"";l.el.style.filter=j===i?"":`blur(calc(${i<0?6:Math.min(d*1.5,6)}*var(--l)*.8))`;if(j!==i)plain(l.spans)});place(true);}
    const l=lines[i];if(l)light(l.spans,l.starts,t,look.words);
  }
  let placed=null;
  function place(moves){
    const i=Math.max(now,0),l=lines[i]?.el;if(!l)return;
    const y=l.offsetTop+l.offsetHeight/2,by=y-(placed??y);placed=y;list.style.transform=`translateY(${-y}px)`;
    if(moves!==true||still||Math.abs(by)<1)return;
    lines.forEach(({el},j)=>{el.getAnimations().filter(a=>a.id==="glide").forEach(a=>a.cancel());
      el.animate([{transform:`translateY(${by}px)`},{transform:"none"}],{id:"glide",duration:420,delay:Math.min(Math.abs(j-(by>0?i-1:i+1))*30,300),easing:"cubic-bezier(.4,.8,.6,1)",fill:"backwards"})});
  }
  const controls=song.querySelector(".controls");new ResizeObserver(()=>stage.style.setProperty("--drop",controls.offsetHeight/2+"px")).observe(controls);

  // MARK: colors and the drifting spots
  const random=()=>[Math.random(),Math.random()];
  let spotsA=Array.from({length:8},random),spotsB=spotsA.map(random),spotT=0,spots=spotsA,moving=false;
  const eight=c=>Array.from({length:8},(_,i)=>c[i%c.length]);
  const target=()=>({back:eight(look.back<0?track.colors.map(rgb):shades(look.back)),col:look.back<0?track.glow.map(rgb):lit(look.back)});
  let shown=target(),before=shown,began=-1e4,over=1;
  const NEW=5;  // BackgroundView.swift: a new song blends for 5 s and starts slowly, a pick in the settings takes 1 and starts at once
  const blend=seconds=>{before=shown;began=performance.now();over=seconds};
  const ease=(a,b,k)=>a.map((c,i)=>c.map((v,j)=>v+(b[i][j]-v)*k));

  // MARK: settings, the same ones as the app
  const panel=make(`<div class="panel shut" role=dialog aria-label=Settings></div>`,stage);
  const TIPS={Size:"How big the words are",Drift:"How fast the colors drift",Brightness:"How strong it shines",Depth:"How far it reaches in",Sensitivity:"How much it reacts to the music","Snap back":"How fast it settles after a beat",Speed:"How fast the shape itself moves, with or without a beat",Beat:"Pushes out on each kick",Breathe:"Swells with the music",Flow:"The music runs along the edge",Ambient:"Moves by itself"};
  const row=(name,inner,tip=TIPS[name])=>`<div class=row><span><span data-tip="${tip}" data-at=beside>${name}</span></span>${inner}</div>`;
  const seg=(key,opts,cls="")=>`<div class="seg ${cls}" role=group style="--n:${opts.length}"><i></i>${opts.map(([n,v])=>`<button data-k=${key} data-v=${v}${TIPS[n]?` data-tip="${TIPS[n]}"`:""}>${n}</button>`).join("")}</div>`;
  const toggle=(key,name)=>`<button class=switch role=switch aria-label="${name}" data-t=${key}></button>`;
  const slide=(name,key,min,max=1)=>row(name,`<div class=slide><input type=range min=${min} max=${max} step=.005 data-r=${key} aria-label="${name}"><i></i></div>`);
  const pic=c=>`<em class=pic data-w=${c}><span class=two>${["Sing it to","me again"].map(l=>`<span>${l.split(" ").map(w=>`<b>${w}</b>`).join(" ")}</span>`).join("")}</span></em>`;
  panel.innerHTML=`<div class=row><strong>Settings</strong><button class="quiet reset" data-a=reset><span>Reset to defaults</span><span>Undo</span></button><button class="quiet x" data-a=close aria-label="Close settings" data-tip=Close><svg viewBox="0 0 24 24"><path d="M4 4l16 16M20 4L4 20"/></svg></button></div>
<section data-s=lyrics><div class=row><b>Lyrics</b>${toggle("lyrics","Lyrics")}</div><div class=body><div class=tiles>${[["Line","line"],["Smooth","smooth"],["Word","word"]].map(([n,v])=>`<button class=tile data-k=words data-v=${v}>${pic(v)}${n}</button>`).join("")}</div>${row("Size",seg("size",[["Small",.8],["Medium",1],["Large",1.25]]))}</div></section>
<section><div class=row><b>Background</b></div><div class=body><div class=dots>${[["Album colors",-1],...PRESETS].map(([n,v])=>{const c=(v<0?track.colors.map(rgb):shades(v)).slice(0,3).map(css);return`<button class=dot data-k=back data-v=${v} aria-label="${n}" data-tip="${n}"><i style="background:linear-gradient(135deg,${c})"></i></button>`}).join("")}<label class=dot data-tip="Your own color" style="position:relative;box-sizing:border-box"><i style="background:#ffffff1f">+</i><input type=color aria-label="Your own color" value="#7a3cff"></label></div>${row("Movement",seg("drift",[["Still",0],["Slow",40],["Medium",20],["Fast",8]]),TIPS.Drift)}</div></section>
<section><div class=row><b>Live covers</b>${toggle("covers","Live covers")}</div></section>
<section data-s=glow><div class=row><b>Glow</b>${toggle("glow","Glow")}</div><div class=body><div class=kind>Motion</div><div class="tiles ways">${["Breathe","Beat","Flow","Ambient"].map(n=>`<button class="tile live" data-k=way data-v=${n.toLowerCase()} data-tip="${TIPS[n]}"><canvas width=126 height=100></canvas><span>${n}</span></button>`).join("")}</div><div class=kind>Shape</div><div class="tiles shapes">${["Wave","Liquid","Swells","Ribbon","Smoke","Lights"].map((n,i)=>`<button class="tile live" data-k=style data-v=${i}><canvas width=126 height=100></canvas><span>${n}</span></button>`).join("")}</div>${slide("Brightness","amount",.05)}${slide("Depth","reach",.1)}${slide("Speed","speed",0,2.4)}<div class=fold data-in="beat breathe flow"><div><div class=beats>${slide("Sensitivity","react",0)}</div></div></div><div class=fold data-in=beat><div><div class=beats>${slide("Snap back","snap",0)}</div></div></div></div></section>
<div class=outside>${[["Coffee","Buy me a coffee","https://ko-fi.com/saarthr",'<path d="M5 9h11v6a4 4 0 0 1-4 4H9a4 4 0 0 1-4-4zM16 10.5h1.5a2.5 2.5 0 0 1 0 5H16M8.5 3v2.5M12.5 3v2.5"/>'],["Star","Star on GitHub","https://github.com/SaarthurR/lyricist",'<path d="M12 3.5l2.6 5.3 5.9.9-4.25 4.1 1 5.8L12 16.9l-5.25 2.7 1-5.8L3.5 9.7l5.9-.9z"/>'],["Report","Report an issue","https://github.com/SaarthurR/lyricist/issues/new",'<path d="M5 4h14a2 2 0 0 1 2 2v9a2 2 0 0 1-2 2h-5l-4 3.5V17H5a2 2 0 0 1-2-2V6a2 2 0 0 1 2-2z"/><path d="M12 7.5v3.5M12 13.7v.1" class=mark />']].map(([n,tip,to,d])=>`<a href="${to}" target=_blank rel=noopener data-tip="${tip}">${icon(d)}${n}</a>`).join("")}</div>`;
  // Two lines, both lit until the pointer is on them. Then they are sung in a loop, and the other two dim.
  let sung=null,sungAt=0;const pics=[...panel.querySelectorAll(".pic")].map(el=>({el,tile:el.parentElement,style:el.dataset.w,rows:[...el.querySelectorAll(".two>span")].map(r=>[...r.children])}));
  for(const p of pics){
    const on=()=>{sung=p;sungAt=performance.now();pics.forEach(q=>q.tile.style.opacity=q===p?1:.4)},off=()=>{if(sung!==p)return;sung=null;pics.forEach(q=>{q.tile.style.opacity="";q.rows.forEach(r=>plain(r))})};
    p.tile.addEventListener("pointerenter",on);p.tile.addEventListener("pointerleave",off);
  }
  function singPicture(n){
    if(!sung||still)return;const t=(n-sungAt)/1000%3.6;
    sung.rows.forEach((row,i)=>{const at=i*1.8;t>=at&&t<at+1.8?light(row,row.map((_,k)=>at+.15+k*.45),t,sung.style):plain(row,.32)});
  }
  const folds=[...panel.querySelectorAll(".fold")],sliders=[...panel.querySelectorAll("[data-r]")];
  let W=1200,H=750,narrow=false,short=false,open=false,l=0,toL=0;  // l: the size of the lyrics
  const movers=[".cover",".name",".artist",".controls",".words"].map(q=>song.querySelector(q)),flips=new Map();let changing=false;
  function glideTo(change){  // what moves gets its new place and size at once and is drawn on its way there: no layout, no text set anew, for each frame
    if(changing||still)return change();
    const at=()=>movers.map(el=>{const b=el.getBoundingClientRect();return[el===movers[4]?b.left:b.left+b.width/2,b.top+b.height/2,b.height]}),from=at(),size=l*(+getComputedStyle(list).scale||1),sized=look.size;
    changing=true;change();changing=false;
    for(const f of flips.values())f.cancel();
    const[time,...curve]=getComputedStyle(stage).getPropertyValue("--move").trim().split(" "),how={duration:parseFloat(time)*1000,easing:curve.join(" ")};
    const fly=(el,start,end)=>{const f=el.animate([start,end],how);flips.set(el,f);f.onfinish=()=>flips.delete(el)};
    if(size&&sized===shownSize){l=toL;stage.style.setProperty("--l",l+"px");place();if(Math.abs(size/l-1)>.001)fly(list,{scale:size/l},{scale:1})}shownSize=look.size;
    at().forEach(([x,y,h],i)=>{const[a,b,was]=from[i],k=i<3&&h?was/h:1;if(Math.abs(a-x)+Math.abs(b-y)+Math.abs(k-1)>.01)fly(movers[i],{transform:`translate(${a-x}px,${b-y}px) scale(${k})`},{transform:"none"})});
  }
  let shownSize=look.size;
  const apply=()=>glideTo(applyNow),show=yes=>{glideTo(()=>showNow(yes));(yes?panel.querySelector("[data-a=close]"):gear).focus({preventScroll:true})};
  function applyNow(){
    for(const b of panel.querySelectorAll("[data-k]")){const on=String(look[b.dataset.k])===b.dataset.v;b.setAttribute("aria-pressed",on);if(on&&b.parentElement.matches(".seg"))b.parentElement.style.setProperty("--i",[...b.parentElement.children].indexOf(b)-1)}
    for(const b of panel.querySelectorAll("[data-t]")){b.setAttribute("aria-checked",look[b.dataset.t]);b.closest("section").classList.toggle("off",!look[b.dataset.t])}
    for(const r of sliders)r.value=look[r.dataset.r];
    panel.querySelector("label.dot").setAttribute("aria-pressed",look.back>=0&&!PRESETS.some(p=>p[1]===look.back));
    for(const f of folds){const shut=!f.dataset.in.split(" ").includes(look.way);f.classList.toggle("shut",shut);f.inert=shut}
    const picked=viewOf(look.cover,look.lyrics);stage.dataset.view=view();stage.classList.toggle("nolyrics",!hasWords());song.querySelector(".cover").inert=!look.cover;stage.classList.toggle("nofilm",!look.covers);offerUndo();
    const[button,tray]=views.children;button.innerHTML=icon(VIEWS[picked][1]);button.setAttribute("aria-label","Layout: "+VIEWS[picked][0]);
    tray.style.setProperty("--i",Object.keys(VIEWS).indexOf(picked));for(const b of tray.querySelectorAll("button"))b.setAttribute("aria-pressed",b.dataset.view===picked);
    layout();
  }
  let undo=null;const resetButton=panel.querySelector(".reset");  // the old settings, until one of them is changed
  function offerUndo(){resetButton.classList.toggle("undo",!!undo);resetButton.setAttribute("aria-label",undo?"Undo":"Reset to defaults");const w=resetButton.children[+!!undo].offsetWidth;if(w)resetButton.style.width=w+24+"px"}
  const rings=[...panel.querySelectorAll(".tiles")].map(t=>[t,make("<i class=ring></i>",t)]);
  function layout(){
    const spotsOf=rings.map(([tiles])=>{const b=tiles.querySelector("[aria-pressed=true]");return b&&[b.offsetWidth,b.firstElementChild.offsetHeight,b.offsetLeft,b.offsetTop]}),low=controls.offsetHeight;  // measured first and written after, or the browser lays the page out again for each one
    // Sized with both folds open, so the panel keeps its scale when one folds away.
    const tall=folds.map(f=>f.firstChild.firstChild.offsetHeight);
    const full=panel.scrollHeight-folds.reduce((h,f,i)=>h+f.offsetHeight*(1-8/tall[i]),0)+tall[0]+tall[1]-16;
    rings.forEach(([,ring],i)=>{const b=spotsOf[i];if(b){ring.style.width=b[0]+"px";ring.style.height=b[1]+"px";ring.style.transform=`translate(${b[2]}px,${b[3]}px)`}});
    const u=W/1200,z=narrow||short?1:Math.min(1,(H-32)/(full||700)),docked=open&&!narrow,seen=view(),both=seen==="both";
    const sw=docked?1200-(332*z+16)/u:1200,column=both?sw/2:sw;
    const set=(k,v)=>stage.style.setProperty(k,v);
    set("--u",u+"px");set("--z",z);set("--sw",sw);const side=Math.max(160,Math.min(both&&!(short&&docked)?550:700,(short&&docked?sw:column)*.78,narrow?both?500:440:420));
    const title=seen==="name"?narrow?110:Math.min(76,Math.max(34,sw*.055)):seen==="lyrics"?18:Math.max(18,side*.0545),by=seen==="name"?title*.4:seen==="lyrics"?14:Math.max(14,side*.038);
    set("--side",side);set("--bar",look.cover?side:narrow?900:Math.min(470,sw*.6));set("--title",title);set("--by",by);
    const foot=Math.max(narrow?13:0,18*u)*1.2+Math.max(narrow?11:0,14*u)*1.3+17*u+low;  // name, artist and controls at the bottom, under the lyrics
    set("--sink",H/2-foot/2-(narrow?14:24*u)+"px");set("--clear",100-(foot+48*u)/H*100+"%");
    toL=Math.min(1,Math.max(.5,sw/1470))*look.size*u*(narrow?1.8:1);
  }
  function showNow(yes){open=yes;onToggle?onToggle():layout();stage.style.setProperty("--move","var(--dock)");panel.classList.toggle("shut",!yes);corner.classList.toggle("gone",yes&&!narrow);stage.classList.toggle("open",yes);if(yes)onSettings?.()}
  gear.onclick=()=>show(!open);
  panel.onclick=e=>{const b=e.target.closest("button");if(!b)return;const{k,v,t,a}=b.dataset;if(k==="back"||a==="reset")blend(1);
    const old={...look};if(k||t)undo=null;if(k)look[k]=k==="words"||k==="way"?v:JSON.parse(v);else if(t){look[t]=!look[t];stage.style.setProperty("--move","var(--words)")}else if(a==="reset"){Object.assign(look,undo??FRESH);undo=undo?null:old}else return show(false);
    apply()};
  panel.oninput=e=>{const r=e.target;undo=null;if(r.dataset.r)look[r.dataset.r]=+r.value;else{blend(1);look.back=parseInt(r.value.slice(1),16)}apply()};
  addEventListener("keydown",e=>{if(e.key==="Escape"&&open)show(false)});
  // A click anywhere else closes them too, and still does its own job. A drag that ends outside is not a click.
  let press=null;addEventListener("pointerdown",e=>{press=panel.contains(e.target)||gear.contains(e.target)?null:e},true);
  stage.closest("main").addEventListener("click",e=>{if(open&&press&&Math.hypot(e.clientX-press.clientX,e.clientY-press.clientY)<10)show(false);press=null});

  // Tip.swift: one small label on top of everything. Each one waits.
  const tip=make("<div class=tip aria-hidden=true></div>",stage.closest("main"));let tipOf=null;
  const showTip=el=>{
    if(el===tipOf)return;tipOf=el;tip.classList.remove("on");if(!el)return;
    const b=el.getBoundingClientRect(),m=stage.closest("main").getBoundingClientRect(),at=el.dataset.at;
    tip.textContent=el.dataset.tip;const w=tip.offsetWidth,x=at==="beside"?b.left-w-32:b.left+b.width/2-w/2,y=at==="beside"?b.top+b.height/2-12:at==="inside"?b.bottom-40:b.bottom+5;
    tip.style.left=Math.max(8,Math.min(x,m.width-w-8))+"px";tip.style.top=y-m.top+"px";tip.classList.add("on");
  };
  const main=stage.closest("main");
  let clicked=[];main.addEventListener("pointerdown",e=>{clicked=[e.clientX,e.clientY];tip.classList.remove("on")},true);  // no tip after a press until the pointer moves on
  main.addEventListener("pointerover",e=>{if(e.pointerType==="mouse"&&(e.clientX!==clicked[0]||e.clientY!==clicked[1]))showTip(e.target.closest("[data-tip]"))});main.addEventListener("pointerleave",()=>showTip(null));main.addEventListener("wheel",()=>showTip(null),{passive:true});
  // The time a click on the bar would go to.
  const peek=make("<div class=tip aria-hidden=true></div>",main),noPeek=()=>peek.classList.remove("on");peek.style.transitionDelay="0s";
  bar.addEventListener("pointermove",e=>{
    if(e.pointerType!=="mouse"||held)return noPeek();
    const b=bar.getBoundingClientRect(),m=main.getBoundingClientRect(),k=Math.max(0,Math.min(1,(e.clientX-b.left)/b.width));
    peek.textContent=clock(k*track.length);peek.style.left=b.left+k*b.width-m.left-peek.offsetWidth/2+"px";peek.style.top=b.top-m.top-22+"px";peek.classList.add("on")});
  for(const n of["pointerleave","pointerdown"])bar.addEventListener(n,noPeek);

  const cover=song.querySelector(".cover"),card=cover.firstChild,[art,rear]=card.children,lean=[0,0],leaning=[0,0];let aim=null;
  if(!still){
    cover.addEventListener("pointermove",e=>{if(e.pointerType!=="mouse")return;const b=cover.getBoundingClientRect(),at=(p,from)=>Math.max(-1,Math.min(1,(p-from)/b.width*2-1));aim=[at(e.clientX,b.left),at(e.clientY,b.top)]});
    cover.addEventListener("pointerleave",()=>{aim=null});
  }
  let angle=0,spin=0,goal=0,spring=[.7,.8],grab=null,most=7,isBack=false;  // CoverCard.swift: a swipe or a drag turns it over
  const facing=a=>Math.round(a/180)%2!==0;
  const turnTo=(to,s=[.7,.8])=>{goal=to;spring=s},face=(yes,s)=>{if(facing(goal)!==yes)turnTo(goal+(yes?180:-180),s)};
  const hold=()=>{lesson=null;learned=true;grab??={from:Math.round(angle/180)*180,x:0,v:0}};
  const pullCard=(dx,ms)=>{grab.x+=dx;grab.v=grab.v*.6+dx/Math.max(ms,1)*.4;angle=grab.from+Math.max(-180,Math.min(180,grab.x/cover.offsetWidth*180))};
  const release=()=>{if(!grab)return;const{from,x,v}=grab,far=x+v*180;grab=null;turnTo(Math.abs(far)>cover.offsetWidth*.35?from+(far>0?180:-180):from)};
  let wheeled=-1e4,coasting=false,down=null,dropped=false;
  cover.addEventListener("wheel",e=>{
    const n=performance.now(),gap=n-wheeled,side=Math.abs(e.deltaX)>Math.abs(e.deltaY);if(gap>160)coasting=false;
    if(!side&&!grab&&!coasting)return;
    e.preventDefault();e.stopPropagation();wheeled=n;if(coasting)return;
    hold();pullCard(-e.deltaX*1.4,Math.min(gap,40));if(Math.abs(grab.x)>cover.offsetWidth*.7){coasting=true;release()}
  },{passive:false});
  cover.addEventListener("pointerdown",e=>{down={x:e.clientX,y:e.clientY,at:e.timeStamp};dropped=false});
  cover.addEventListener("pointermove",e=>{
    if(!down||!e.buttons)return;const dx=e.clientX-down.x;
    if(!dropped){if(Math.abs(dx)<8||Math.abs(dx)<Math.abs(e.clientY-down.y))return;dropped=true;cover.setPointerCapture(e.pointerId);hold()}
    if(grab)pullCard(dx,e.timeStamp-down.at);down={x:e.clientX,y:down.y,at:e.timeStamp};
  });
  for(const n of["pointerup","pointercancel"])cover.addEventListener(n,()=>{if(dropped)release();down=null});
  cover.addEventListener("click",e=>{if(dropped){e.preventDefault();e.stopPropagation();dropped=false}},true);
  cover.addEventListener("keydown",e=>{if(e.key==="ArrowLeft"||e.key==="ArrowRight"){e.preventDefault();lesson=null;learned=true;turnTo(goal+(e.key==="ArrowRight"?180:-180))}});
  let lesson=null,learned=false;const swipeWords=cover.querySelector(".swipe");
  function teach(n){
    if(lesson===null)return swipeWords.classList.remove("on");
    const t=(n-lesson)/1000;swipeWords.classList.toggle("on",t>1.6&&t<7.5);
    if(t>2.4&&t<5.4)face(true,[1.1,.9]);else if(t>=5.4){face(false,[1.1,.9]);if(t>7.5)lesson=null}
  }
  const softened={};  // SoftCover in CoverCard.swift: blurred once, small, not again for every frame of a turn or a scroll
  const softCover=src=>softened[src]??=(async()=>{
    const image=new Image(),n=64,wide=16,c=document.createElement("canvas"),g=c.getContext("2d");image.src=src;await image.decode();c.width=c.height=n;g.drawImage(image,0,0,n,n);
    const data=g.getImageData(0,0,n,n),weights=Array.from({length:2*wide+1},(_,i)=>Math.exp(-((i-wide)**2)/125)),all=weights.reduce((a,b)=>a+b),clamp=v=>Math.max(0,Math.min(n-1,v));
    let from=Float32Array.from(data.data);
    for(const[dx,dy]of[[1,0],[0,1]]){const to=new Float32Array(from.length);for(let y=0;y<n;y++)for(let x=0;x<n;x++)for(let i=0;i<=2*wide;i++){const k=(clamp(y+dy*(i-wide))*n+clamp(x+dx*(i-wide)))*4,o=(y*n+x)*4;for(let j=0;j<4;j++)to[o+j]+=from[k+j]*weights[i]/all}from=to}
    for(let o=0;o<from.length;o+=4){const grey=.213*from[o]+.715*from[o+1]+.072*from[o+2];for(let j=0;j<3;j++)data.data[o+j]=(grey+(from[o+j]-grey)*1.35)*.58;data.data[o+3]=255}
    g.putImageData(data,0,0);return c.toDataURL()})();
  let album=null,listed=null,leftAt=0;
  function writeAlbum(){
    if(album!==track.album){
      album=track.album;const min=Math.round(album.songs.reduce((s,x)=>s+x[1],0)/60);
      rear.innerHTML=`<b></b><div class=songs tabindex=-1><a class=album href="${album.page}" target=_blank rel=noopener draggable=false><span data-tip="Open in Apple Music"><strong>${album.name}</strong><small>${album.songs.length} songs, ${min} min</small></span></a>${album.songs.map(([name,s])=>{const[,title,rest]=name.match(/^(.+?)(\s+\(.*)?$/);return`<button><span>${title}</span><small>${rest?.trim()??""}</small><time>${clock(s)}</time></button>`}).join("")}</div>`;
      [...rear.querySelectorAll("button")].forEach((b,i)=>{const s=SONGS.find(s=>s.album===album&&s.name===album.songs[i][0]);b.onclick=()=>{if(!s)return visit(album.page);load(s);start()}});
    }
    const{cover}=track;softCover(cover).then(soft=>{if(track.cover===cover)rear.firstChild.style.backgroundImage=`url(${soft})`});
    const rows=[...rear.querySelectorAll("button")],at=album.songs.findIndex(x=>x[0]===track.name);
    rows.forEach((b,i)=>{b.classList.toggle("on",i===at);b.style.setProperty("--f",Math.min(1,Math.abs(i-at)/6))});listed=rows[at];center();
  }
  const visit=url=>window.open(url,"_blank","noopener");
  function center(){const box=rear.querySelector(".songs");if(box&&listed)box.scrollTo({top:listed.offsetTop+listed.offsetHeight/2-box.clientHeight/2,behavior:still?"auto":"smooth"})}
  rear.addEventListener("pointerleave",()=>{leftAt=performance.now()});rear.addEventListener("pointerenter",()=>{leftAt=0});
  let give=0,giving=0;  // Wheel in Swipe.swift: a small give at the ends that never has to be scrolled back
  rear.addEventListener("wheel",e=>{
    const box=e.target.closest(".songs"),d=e.deltaY*(e.deltaMode?16:1);if(!box||still||Math.abs(d)<=Math.abs(e.deltaX))return;
    if(d*giving<0)giving=0;
    if(d<0?box.scrollTop<=0:box.scrollTop+box.clientHeight>=box.scrollHeight-1)giving+=d*4/(1+Math.abs(give)/20);
  },{passive:true});
  function stretch(dt){
    const pull=13,push=giving+pull*give,left=Math.exp(-pull*dt);give=(give+push*dt)*left;giving=(giving-pull*push*dt)*left;
    if(Math.abs(give)<.1&&Math.abs(giving)<2)give=giving=0;
    rear.querySelector(".songs").style.translate=give?`0 ${-give}px`:"";
  }
  function tilt(dt,n){
    if(give||giving)stretch(dt);
    teach(n);if(leftAt&&n-leftAt>1500){leftAt=0;center()}
    if(grab&&!down&&n-wheeled>90)release();
    if(still&&!grab)angle=goal;
    else if(!grab&&(angle!==goal||spin)){const w=2*Math.PI/spring[0];for(let t=dt;t>0;t-=.004){const s=Math.min(t,.004);spin+=(w*w*(goal-angle)-2*spring[1]*w*spin)*s;angle+=spin*s}if(Math.abs(goal-angle)<.05&&Math.abs(spin)<.5){angle=goal;spin=0}}else spin=0;
    const over=facing(angle);if(over!==isBack){isBack=over;art.inert=over;rear.inert=!over;card.classList.toggle("turned",over)}
    if(!aim&&!card.style.transform&&!angle)return;
    most+=((isBack?1.5:7)-most)*(1-Math.exp(-dt/.15));
    const w=2*Math.PI/(aim?.35:.6),z=aim?.8:.7,to=aim??[0,0];
    for(let t=dt;t>0;t-=.004){const s=Math.min(t,.004);for(const i of[0,1]){leaning[i]+=(w*w*(to[i]-lean[i])-2*z*w*leaning[i])*s;lean[i]+=leaning[i]*s}}
    const flat=!aim&&[...lean,...leaning].every(v=>Math.abs(v)<.001);if(flat){lean.fill(0);leaning.fill(0)}
    const edge=Math.abs(Math.sin(angle*Math.PI/180));for(const f of[art,rear])f.style.setProperty("--edge",edge.toFixed(3));
    card.style.transform=flat&&!(angle%360)?"":`perspective(${2*cover.offsetWidth}px) rotateY(${lean[0]*most}deg) rotateX(${-lean[1]*most}deg) scale(${1-.1*edge}) rotateY(${angle}deg)`;
  }

  // Two seconds without the pointer (three in the app) and the controls leave, but not before the sound has been found.
  let moved=0;for(const n of["pointermove","pointerdown","focusin","wheel"])stage.addEventListener(n,()=>{moved=performance.now()});

  // The sliders and the glow show the same eased values: close behind a drag, a glide after a click or a reset.
  let dragged=false;const eased={speed:look.speed,amount:look.amount,reach:look.reach,react:look.react,snap:look.snap};
  panel.addEventListener("pointermove",e=>{dragged=e.buttons>0&&e.target.matches("[data-r]")});
  panel.addEventListener("pointerdown",()=>{dragged=false});panel.addEventListener("click",()=>{dragged=false});
  function glide(dt){
    const k=still?1:1-Math.exp(-dt/(dragged?.025:.07));
    if(l!==toL){ // the line being sung stays where it is while the words grow
      l=!l||still||Math.abs(toL-l)<.002?toL:l+(toL-l)*(1-Math.exp(-dt/.09));
      stage.style.setProperty("--l",l+"px");place();
    }
    for(const r of sliders){
      const key=r.dataset.r,d=look[key]-eased[key];eased[key]=Math.abs(d)<.0005?look[key]:eased[key]+d*k;
      r.parentElement.style.setProperty("--v",((eased[key]-r.min)/(r.max-r.min)).toFixed(4));
    }
  }

  // MARK: every frame
  const hear=follower(),hearTile=follower(),wayPicture=document.createElement("canvas");wayPicture.width=126;wayPicture.height=100;const drawWay=painter(wayPicture);
  const[wayPictures,shapePictures]=[".ways canvas",".shapes canvas"].map(q=>[...panel.querySelectorAll(q)].map(c=>c.getContext("2d")));
  const tail=()=>{const past=new Array(172).fill(0);let left=0;return(now,dt)=>{for(left+=dt;left>=1/60;left-=1/60){past.pop();past.unshift(now)}return Array.from({length:64},(_,k)=>{const at=k*170/63,j=Math.floor(at);return past[j]+(past[j+1]-past[j])*(at-j)})}};
  const trail=tail(),trailTile=tail();let swells=0,flows=0;
  let pace=1,kicked=0,swelled=0;  // paused: the glow stands still where it was
  let last=performance.now(),on=0,frame=0,calm=false,turn=0,share=only(look.style),ambient=0,speed=1,flowT=20;
  function tick(n){
    requestAnimationFrame(tick);
    const dt=Math.min(.1,Math.max(0,(n-last)/1000));last=n;glide(dt);mingle(dt);pour(dt);tilt(dt,n);share=crossfade(share,look.style,dt);
    const slow=still?1:1-Math.exp(-dt/.3);const calms=look.way==="ambient";ambient=mix(ambient,+calms,slow);if(!calms){swells=mix(swells,+(look.way!=="beat"),slow);flows=mix(flows,+(look.way==="flow"),slow)}speed=mix(speed,still?+!calms:look.speed,slow);const goes=playing||calms;pace+=(+goes-pace)*(1-Math.exp(-dt/.3));const step=goes||pace>.004?dt*pace:0;flowT+=step*speed;if(playing&&!held&&time()>=track.length-CROSS)skip(1);const t=time(),b=Math.min(track.beat.length-1,Math.floor(t*30));
    if(playing){kicked=track.beat[b]/255;swelled=track.swell[b]/255}
    const kick=REST+(1-REST)*hear(kicked,eased.react,eased.snap,step),size=HUSH+(1-HUSH)*swelled,heard=mix(kick,size,swells),beat=mix(heard,breath(flowT),ambient),music=mix(eased.react,.45+.55*eased.react,swells);
    const want=!look.glow?0:goes?1:on;on+=(want-on)*(1-Math.exp(-dt/(want>on?.65:1.15)));
    const drift=moving?NEW:look.drift;if(drift&&!still){spotT+=dt/drift;if(spotT>=1){moving=false;spotT=0;spotsA=spotsB;spotsB=spotsA.map(random)}const k=spotT*spotT*(3-2*spotT);spots=ease(spotsA,spotsB,k)}
    const goal=target(),p=Math.max(0,Math.min(1,(n-began)/1000/over)),k=over===NEW?p*p*(3-2*p):1-(1-p)**2;shown={back:ease(before.back,goal.back,k),col:ease(before.col,goal.col,k)};
    const v={t:flowT,halo:ambient*.5,flows:flows*(1-ambient),trail:trail(heard,step),at:spots,...shown};
    if(!calm||turn++%2)draw({...v,...eased,react:mix(music,CALM,ambient),beat,on:still?1:on,share});
    sing(t);showTime(t,dt);singPicture(n);{const rests=playing&&!open&&(sounded>0||gone)&&lesson===null&&!grab&&n-moved>2000;if(rests&&!stage.classList.contains("rest"))face(false,[.95,.9]);stage.classList.toggle("rest",rests)}
    if(open&&frame++%2===0&&drawWay){
      const kick=hearTile(Math.exp(-3.2*(n/1000*1.2%1)),.4,.15,dt*2),size=HUSH+(1-HUSH)*pretend(n/1000),past=trailTile(size,dt*2),rest=breath(flowT);
      wayPictures.forEach((c,i)=>{drawWay({...v,tile:1,amount:.75,reach:.7,beat:[size,kick,size,rest][i],react:i<3?1:CALM,on:1,flows:+(i===2),trail:past,halo:i===3?.5:0,share:only(look.style)});c.drawImage(wayPicture,0,0)});
      const beat=mix(mix(kick,size,swells),rest,ambient);
      shapePictures.forEach((c,i)=>{drawWay({...v,tile:1,amount:.75,reach:.7,beat,react:mix(1,CALM,ambient),on:1,trail:past,share:only(i)});c.drawImage(wayPicture,0,0)});
    }
  }
  // MARK: from song to song, also when one ends. As in the app, a new song blends slowly and the spots move on.
  function load(to){
    stage.style.setProperty("--move","var(--words)");
    const first=!list;track=to;base=0;stamp=performance.now();if(!first){blend(NEW);spotsA=spots;spotsB=spotsA.map(random);spotT=0;moving=true}
    audio=track.audio;asked=stamp;gone=!!track.broken;soundButton.style.display=gone?"none":"";try{audio.currentTime=0}catch{}
    art.href=track.page;art.setAttribute("aria-label",`Open ${track.name} in Apple Music`);
    const quiet=first||still,fade=(el,to,ms,done)=>{if(quiet)return done();el.animate([{opacity:to?0:getComputedStyle(el).opacity},{opacity:to}],{duration:ms,easing:"ease-in-out",fill:"forwards"}).onfinish=done};
    const old=[...art.children],picture=make(`<b style="background-image:url(${track.cover})"></b>`,art);fade(picture,1,800,()=>old.forEach(o=>o.remove()));
    if(track.video&&!still){const film=make(`<video src=${track.video} muted loop playsinline aria-hidden=true></video>`,picture);film.muted=true;film.addEventListener("playing",()=>film.classList.add("on"),{once:true})}
    for(const key of["name","artist"]){
      const el=song.querySelector("."+key),was=[...el.children];if(was.at(-1)?.textContent===track[key])continue;
      for(const w of was){w.className="was";fade(w,0,350,()=>w.remove())}
      fade(make(`<span>${track[key]}</span>`,el),1,350,()=>{});
    }
    panel.querySelector('[data-v="-1"] i').style.background=`linear-gradient(135deg,${track.colors.slice(0,3).map(n=>css(rgb(n)))})`;
    writeAlbum();if(track.silent)track.ask();showWords();apply();onSong?.(track);
  }
  function skip(by){const step=mixed&&by>0?1+Math.floor(Math.random()*(SONGS.length-1)):by;load(SONGS[(SONGS.indexOf(track)+step+SONGS.length)%SONGS.length]);start()}
  load(track);for(const s of SONGS)new Image().src=s.cover;
  buttons();if(playing)audio.play().catch(()=>{});requestAnimationFrame(tick);
  return{look,time,teach(){if(!learned&&!still){learned=true;lesson=performance.now()}},get open(){return open},calm(yes){calm=yes},resize(w,h,n,room,low){
    W=w;H=h;stage.style.height=h+"px";const cw=Math.round(w),ch=Math.round(h);if(canvas.width!==cw)canvas.width=cw;if(canvas.height!==ch)canvas.height=ch;
    const out=n||low;if(out!==(narrow||short))(out?stage.parentElement:stage).append(panel);
    narrow=n;short=low;
    panel.style.setProperty("--room",Math.max(160,room)+"px");layout();
  }};
}
