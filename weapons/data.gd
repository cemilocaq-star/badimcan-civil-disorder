extends RefCounted
# hissə: [forma, ölçü x,y,z, yer x,y,z, rəng, skin boyanır]. b=qutu, c=silindr(radius,_,uzunluq), n=konus, s=ellipsoid, t=halqa(daxili,xarici)
const RARITY := [["Adi", 60], ["Nadir", 25], ["Epik", 12], ["Əfsanəvi", 3]]
# ad, rəng, metallik, nadirlik
const SKINS := [["Zavod", "", .0, 0], ["Badımcan", "7b1fa2", .2, 1], ["Neon", "00e5ff", .4, 2], ["Qızıl", "ffc107", 1.0, 3]]
const WEAPONS := [
{"id": "pistol", "name": "Tapança", "troll": false, "speed": 70.0, "grav": 0.0, "life": .8, "power": 9.0, "lift": 4.0, "cool": .25, "n": 1, "spread": .0, "proj": ["s", Vector3(.1, .1, .5), "ffee58"], "parts": [
	["b",.16,.2,.75, 0,.12,.2,"37474f",true], ["b",.14,.45,.22, 0,-.18,-.08,"212121",false], ["c",.05,0,.2, 0,.14,.65,"90a4ae",false], ["t",.07,.1,0, 0,-.05,.12,"212121",false], ["b",.04,.07,.06, 0,.26,.52,"111111",false]]},
{"id": "rifle", "name": "Avtomat", "troll": false, "speed": 90.0, "grav": 0.0, "life": .9, "power": 8.0, "lift": 3.0, "cool": .11, "n": 1, "spread": .02, "proj": ["s", Vector3(.08, .08, .7), "ffab40"], "parts": [
	["b",.18,.24,.9, 0,.1,.1,"455a64",true], ["c",.05,0,.75, 0,.13,.9,"263238",false], ["c",.08,0,.45, 0,.1,.72,"5d4037",false], ["b",.13,.45,.2, 0,-.22,.22,"212121",false], ["b",.14,.22,.5, 0,.02,-.55,"5d4037",false], ["c",.07,0,.35, 0,.31,.1,"111111",false]]},
{"id": "shotgun", "name": "Pompalı", "troll": false, "speed": 60.0, "grav": 2.0, "life": .35, "power": 14.0, "lift": 6.0, "cool": .8, "n": 7, "spread": .09, "proj": ["s", Vector3(.1, .1, .2), "fff59d"], "parts": [
	["b",.18,.22,.55, 0,.08,-.05,"424242",true], ["c",.065,0,1.0, 0,.15,.65,"616161",false], ["c",.055,0,.85, 0,.02,.58,"424242",false], ["c",.09,0,.35, 0,.02,.55,"6d4c41",false], ["b",.14,.24,.55, 0,-.04,-.55,"6d4c41",false]]},
{"id": "banana", "name": "Banan Atan", "troll": true, "speed": 28.0, "grav": 14.0, "life": 2.5, "power": 10.0, "lift": 11.0, "cool": .45, "n": 1, "spread": .0, "proj": ["s", Vector3(.2, .2, .7), "ffeb3b"], "parts": [
	["c",.2,0,.9, 0,.1,.2,"8e24aa",true], ["t",.2,.3,0, 0,.1,.68,"ff9800",false], ["s",.18,.18,.6, .12,.34,.1,"ffeb3b",false], ["s",.18,.18,.6, -.12,.34,.0,"fdd835",false], ["b",.14,.4,.2, 0,-.18,-.05,"5d4037",false]]},
{"id": "chicken", "name": "Toyuq Blasteri", "troll": true, "speed": 22.0, "grav": 9.0, "life": 2.5, "power": 13.0, "lift": 9.0, "cool": .6, "n": 1, "spread": .03, "proj": ["s", Vector3(.6, .55, .7), "fafafa"], "parts": [
	["s",.6,.55,.85, 0,.1,.1,"fafafa",true], ["s",.34,.34,.34, 0,.45,.5,"fafafa",true], ["n",.09,0,.25, 0,.43,.75,"ff9800",false], ["s",.08,.2,.18, 0,.67,.5,"e53935",false], ["s",.07,.07,.07, .14,.52,.62,"111111",false], ["s",.07,.07,.07, -.14,.52,.62,"111111",false], ["c",.06,0,.3, 0,-.25,0,"ff9800",false]]},
{"id": "slipper", "name": "Nəhəng Şəp-şəp", "troll": true, "speed": 40.0, "grav": 0.0, "life": .09, "power": 20.0, "lift": 12.0, "cool": .7, "n": 1, "spread": .0, "proj": ["s", Vector3(.5, .5, .5), "ff80ab"], "parts": [
	["s",.75,.16,1.4, 0,.15,.55,"ff4081",true], ["t",.2,.28,0, 0,.2,.75,"1e88e5",false], ["c",.06,0,.4, 0,.1,-.2,"ff4081",true]]},
{"id": "plunger", "name": "Vantuz", "troll": true, "speed": 35.0, "grav": 0.0, "life": .25, "power": -16.0, "lift": 7.0, "cool": .8, "n": 1, "spread": .0, "proj": ["s", Vector3(.45, .45, .25), "d32f2f"], "parts": [
	["c",.06,0,1.3, 0,.1,.25,"a1887f",false], ["n",.34,0,.35, 0,.1,1.0,"d32f2f",true], ["t",.24,.34,0, 0,.1,.86,"b71c1c",false]]},
{"id": "fish", "name": "Balıq Topu", "troll": true, "speed": 24.0, "grav": 11.0, "life": 2.5, "power": 22.0, "lift": 12.0, "cool": 1.3, "n": 1, "spread": .0, "proj": ["s", Vector3(.45, .6, 1.2), "4fc3f7"], "parts": [
	["c",.3,0,1.1, 0,.12,.2,"00897b",true], ["t",.3,.42,0, 0,.12,.78,"ffd54f",false], ["s",.3,.42,.55, 0,.12,.95,"4fc3f7",false], ["s",.07,.07,.07, .14,.24,1.05,"111111",false], ["b",.04,.45,.25, 0,.12,-.45,"4fc3f7",false], ["b",.14,.4,.2, 0,-.25,.0,"455a64",false]]},
{"id": "meme", "name": "Mem Silahı", "troll": true, "speed": 45.0, "grav": 0.0, "life": 1.2, "power": 7.0, "lift": 14.0, "cool": .5, "n": 1, "spread": .0, "proj": ["s", Vector3(.4, .4, .4), "76ff03"], "parts": [
	["b",.7,.5,.18, 0,.25,.25,"eceff1",true], ["b",.58,.38,.02, 0,.25,.35,"212121",false], ["s",.12,.12,.04, -.13,.31,.37,"76ff03",false], ["s",.12,.12,.04, .13,.31,.37,"76ff03",false], ["b",.3,.06,.02, 0,.15,.37,"76ff03",false], ["b",.14,.4,.2, 0,-.18,.2,"212121",false]]},
{"id": "confetti", "name": "Konfeti Topu", "troll": true, "speed": 18.0, "grav": 8.0, "life": 1.4, "power": 5.0, "lift": 5.0, "cool": .9, "n": 30, "spread": .35, "proj": ["b", Vector3(.1, .02, .16), "ff4081"], "parts": [
	["n",.4,0,-.9, 0,.12,.45,"ff4081",true], ["t",.34,.44,0, 0,.12,.9,"ffea00",false], ["t",.18,.24,0, 0,.12,.45,"00e5ff",false], ["b",.14,.4,.2, 0,-.2,.05,"6a1b9a",false]]}]
