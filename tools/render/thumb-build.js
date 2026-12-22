const fs=require('fs');
const src=fs.readFileSync('/mnt/project-files/squishy-game/samples/index.html','utf8').split('\n');
const lib=src.slice(21,156).join('\n');
const W=1920,H=1080;
const cc=['#ffe066','#ff7fb0','#7fd6ff','#9be88a','#ffffff','#ffb347'];
let conf='';let seed=5;const rnd=()=>(seed=(seed*16807)%2147483647)/2147483647;
for(let i=0;i<70;i++){const x=rnd()*W,y=rnd()*H*0.8,r=rnd()*180,s=.7+rnd()*.9;conf+=`<rect x="${x-13*s}" y="${y-7*s}" width="${26*s}" height="${14*s}" rx="4" fill="${cc[i%6]}" stroke="#2a1840" stroke-width="3" transform="rotate(${r} ${x} ${y})"/>`;}
const html=`<!doctype html><html><head><style>
html,body{margin:0}#wrap{position:relative;width:${W}px;height:${H}px;overflow:hidden;background:#150a33}
#wrap>*{position:absolute;left:0;top:0}
</style>
<script type="importmap">{"imports":{"three":"./node_modules/three/build/three.module.js"}}</script></head>
<body><div id="wrap"><img src="thumb-bg.png" width="${W}" height="${H}" style="filter:saturate(1.25) brightness(1.12) contrast(1.05)">
<svg width="${W}" height="${H}" viewBox="0 0 ${W} ${H}" style="z-index:1">
<defs><radialGradient id="v" cx="50%" cy="50%" r="75%"><stop offset=".55" stop-color="#150a33" stop-opacity="0"/><stop offset="1" stop-color="#150a33" stop-opacity=".75"/></radialGradient>
<radialGradient id="glow" cx="30%" cy="78%" r="45%"><stop offset="0" stop-color="#ff7fb8" stop-opacity=".55"/><stop offset="1" stop-color="#ff7fb8" stop-opacity="0"/></radialGradient></defs>
<rect width="${W}" height="${H}" fill="url(#v)"/><rect width="${W}" height="${H}" fill="url(#glow)"/>${conf}</svg>
<svg width="${W}" height="${H}" viewBox="0 0 ${W} ${H}" style="z-index:3">
<defs><linearGradient id="t1" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="#ffffff"/><stop offset=".55" stop-color="#ffd0e6"/><stop offset="1" stop-color="#ff7fb8"/></linearGradient>
<linearGradient id="t2" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="#fff59a"/><stop offset=".55" stop-color="#ffd23f"/><stop offset="1" stop-color="#ff9a1f"/></linearGradient></defs>
<g transform="rotate(-4 640 230)" font-family="Inter Display,Inter,DejaVu Sans,sans-serif" font-weight="900" font-style="italic" text-anchor="middle" stroke-linejoin="round">
<g transform="translate(0,12)"><text x="640" y="200" font-size="200" letter-spacing="-4" stroke="#1d0f3a" stroke-width="52" fill="#1d0f3a">SQUISHY</text><text x="640" y="380" font-size="190" letter-spacing="-4" stroke="#1d0f3a" stroke-width="52" fill="#1d0f3a">CARNIVAL</text></g>
<text x="640" y="200" font-size="200" letter-spacing="-4" stroke="#1d0f3a" stroke-width="48" fill="#1d0f3a">SQUISHY</text>
<text x="640" y="200" font-size="200" letter-spacing="-4" stroke="#fff" stroke-width="16" fill="url(#t1)" paint-order="stroke">SQUISHY</text>
<text x="640" y="380" font-size="190" letter-spacing="-4" stroke="#1d0f3a" stroke-width="48" fill="#1d0f3a">CARNIVAL</text>
<text x="640" y="380" font-size="190" letter-spacing="-4" stroke="#fff" stroke-width="16" fill="url(#t2)" paint-order="stroke">CARNIVAL</text>
</g></svg>
</div>
<script type="module">
import * as THREE from 'three';
const renderer=new THREE.WebGLRenderer({antialias:true,alpha:true,preserveDrawingBuffer:true});
renderer.setPixelRatio(1);renderer.setSize(${W},${H});renderer.shadowMap.enabled=true;renderer.shadowMap.type=THREE.PCFSoftShadowMap;
renderer.outputColorSpace=THREE.SRGBColorSpace;renderer.setClearColor(0,0);renderer.domElement.style.zIndex=2;document.getElementById('wrap').appendChild(renderer.domElement);
const scene=new THREE.Scene();
scene.add(new THREE.HemisphereLight(0xffffff,0xffc0e0,1.9));
const sun=new THREE.DirectionalLight(0xfff6e8,1.9);sun.position.set(-5,10,8);sun.castShadow=true;sun.shadow.mapSize.set(2048,2048);
Object.assign(sun.shadow.camera,{left:-14,right:14,top:9,bottom:-3,near:1,far:40});sun.shadow.bias=-0.0005;sun.shadow.normalBias=0.03;sun.shadow.radius=6;scene.add(sun);
${lib}
const q=new URLSearchParams(location.search);
const L=JSON.parse(q.get('l')||'null')||[['Dragon',-8.3,0,-1.0,.95,24],['Bunny',-4.3,.85,0,1.15,6],['Octopus',-.2,0,-1.0,.95,-14],['Whale',3.6,0,-2.2,.8,-24],['Strawberry',-6.6,0,3.0,.62,14],['Donut',-2.3,0,3.4,.64,-4],['Cupcake',.9,0,3.0,.62,-12]];
for(const[n,x,y,z,s,ry]of L){const g=new THREE.Group();builders[n](g);g.position.set(x,y,z);g.scale.setScalar(s);g.rotation.y=ry*D;scene.add(g);}
const half=(c,o)=>new THREE.Mesh(new THREE.SphereGeometry(1,48,24,0,Math.PI*2,0,Math.PI/2),new THREE.MeshStandardMaterial({color:c,roughness:.3,side:THREE.DoubleSide,...o}));
const bx=-4.3;const bot=half(0xff4f8f);bot.rotation.x=Math.PI;bot.scale.set(2.05,1.5,2.05);bot.position.set(bx,1.5,0);bot.castShadow=true;scene.add(bot);
const rim=new THREE.Mesh(new THREE.TorusGeometry(2.05,.13,12,60),new THREE.MeshStandardMaterial({color:0xffffff,roughness:.4}));rim.rotation.x=Math.PI/2;rim.position.set(bx,1.5,0);scene.add(rim);
const gr=new THREE.Mesh(new THREE.PlaneGeometry(80,60),new THREE.ShadowMaterial({opacity:.4}));gr.rotation.x=-Math.PI/2;gr.receiveShadow=true;scene.add(gr);
const cam=new THREE.PerspectiveCamera(26,${W}/${H},.1,100);const cy=+(q.get('cy')||5.2),cz=+(q.get('cz')||25),ly=+(q.get('ly')||4.9);
cam.position.set(0,cy,cz);cam.lookAt(0,ly,0);renderer.render(scene,cam);window.done=true;
</script></body></html>`;
fs.writeFileSync(process.argv[2],html);
