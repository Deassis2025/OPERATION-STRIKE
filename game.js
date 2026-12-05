import * as THREE from 'three';

const root=document.querySelector('#game');
const loading=document.querySelector('#loading');
const startBtn=document.querySelector('#start');
const controls=document.querySelector('#controls');
const message=document.querySelector('#message');
const remainingEl=document.querySelector('#remaining');
const healthEl=document.querySelector('#health');
const scene=new THREE.Scene();
scene.background=new THREE.Color(0x9db3bd);
scene.fog=new THREE.Fog(0x9db3bd,24,85);
const camera=new THREE.PerspectiveCamera(68,innerWidth/innerHeight,.1,120);
const renderer=new THREE.WebGLRenderer({antialias:true});
renderer.setPixelRatio(Math.min(devicePixelRatio,1.6));
renderer.setSize(innerWidth,innerHeight);
renderer.shadowMap.enabled=true;
renderer.shadowMap.type=THREE.PCFSoftShadowMap;
root.appendChild(renderer.domElement);
scene.add(new THREE.HemisphereLight(0xdceeff,0x48523c,2));
const sun=new THREE.DirectionalLight(0xffedcf,2.2);sun.position.set(-12,22,10);sun.castShadow=true;scene.add(sun);

const mat=(color,roughness=.9)=>new THREE.MeshStandardMaterial({color,roughness});
const ground=new THREE.Mesh(new THREE.PlaneGeometry(100,100),mat(0x66745b));ground.rotation.x=-Math.PI/2;ground.receiveShadow=true;scene.add(ground);
const grid=new THREE.GridHelper(100,50,0x53634b,0x59694f);grid.position.y=.015;scene.add(grid);
function box(x,y,z,sx,sy,sz,color){const m=new THREE.Mesh(new THREE.BoxGeometry(sx,sy,sz),mat(color));m.position.set(x,y,z);m.castShadow=true;m.receiveShadow=true;scene.add(m);return m}
for(let i=-2;i<=2;i++){box(i*9,1,-18,5,2,2,0x777d76);box(i*9,1,18,5,2,2,0x777d76)}
for(let i=0;i<8;i++){const x=(i%4)*12-18,z=Math.floor(i/4)*15-7;box(x,.7,z,2,1.4,2,0x8a765b)}
// perimeter barriers
box(0,1,-34,70,2,1,0x4b514b);box(0,1,34,70,2,1,0x4b514b);box(-35,1,0,1,2,68,0x4b514b);box(35,1,0,1,2,68,0x4b514b);

function soldier(color){const g=new THREE.Group();const body=new THREE.Mesh(new THREE.CapsuleGeometry(.36,.72,4,8),mat(color));body.position.y=.95;body.castShadow=true;g.add(body);const head=new THREE.Mesh(new THREE.SphereGeometry(.23,12,10),mat(0xc59b76));head.position.y=1.65;head.castShadow=true;g.add(head);const pack=new THREE.Mesh(new THREE.BoxGeometry(.48,.55,.25),mat(0x303a32));pack.position.set(0,1.05,-.32);g.add(pack);return g}
const player=soldier(0x263f35);player.position.set(0,0,8);scene.add(player);
const bots=[];
for(let i=0;i<3;i++){const b=soldier(0x783b31);b.position.set((i-1)*9,0,-10-(i%2)*7);b.userData={alive:true,phase:i*2,hp:2};scene.add(b);bots.push(b)}
let playing=false,health=100,yaw=0,pitch=-.12,moveX=0,moveY=0,lookX=0,lookY=0,last=0;
const clock=new THREE.Clock();
const bullets=[];
function shoot(){if(!playing)return;const dir=new THREE.Vector3();camera.getWorldDirection(dir);const mesh=new THREE.Mesh(new THREE.SphereGeometry(.09,8,8),mat(0xffc34a));mesh.position.copy(camera.position).addScaledVector(dir,.7);scene.add(mesh);bullets.push({mesh,dir:dir.clone(),life:1.6});}
function updateCamera(){const target=player.position.clone().add(new THREE.Vector3(0,1.45,0));const offset=new THREE.Vector3(0,2.4,5.8);offset.applyAxisAngle(new THREE.Vector3(0,1,0),yaw);camera.position.copy(target).add(offset);camera.lookAt(target.clone().add(new THREE.Vector3(Math.sin(yaw)*pitch*3,pitch*4,-Math.cos(yaw)*pitch*3)));}
function start(){playing=true;startBtn.style.display='none';message.textContent='ELIMINE OS 3 BOTS';controls.style.display='block';document.querySelector('#crosshair').style.display='block';}
startBtn.addEventListener('click',start);
document.querySelector('#fire').addEventListener('pointerdown',e=>{e.preventDefault();shoot()});
const zone=document.querySelector('#stick-zone'),stick=document.querySelector('#stick');let stickId=null;
zone.addEventListener('pointerdown',e=>{stickId=e.pointerId;zone.setPointerCapture(stickId);moveStick(e)});
zone.addEventListener('pointermove',e=>{if(e.pointerId===stickId)moveStick(e)});
function moveStick(e){const r=zone.getBoundingClientRect(),cx=r.left+r.width/2,cy=r.top+r.height/2;let dx=e.clientX-cx,dy=e.clientY-cy;const l=Math.hypot(dx,dy),max=43;if(l>max){dx=dx/l*max;dy=dy/l*max}stick.style.transform=`translate(${dx}px,${dy}px)`;moveX=dx/max;moveY=dy/max}
function resetStick(){stickId=null;moveX=moveY=0;stick.style.transform='translate(0,0)'}
zone.addEventListener('pointerup',resetStick);zone.addEventListener('pointercancel',resetStick);
let lookId=null,lastX=0,lastY=0;
renderer.domElement.addEventListener('pointerdown',e=>{if(!playing||e.clientX<innerWidth*.36)return;lookId=e.pointerId;lastX=e.clientX;lastY=e.clientY;renderer.domElement.setPointerCapture(lookId)});
renderer.domElement.addEventListener('pointermove',e=>{if(e.pointerId!==lookId)return;const dx=e.clientX-lastX,dy=e.clientY-lastY;lastX=e.clientX;lastY=e.clientY;yaw-=dx*.006;pitch=THREE.MathUtils.clamp(pitch-dy*.003,-.45,.35)});
renderer.domElement.addEventListener('pointerup',()=>lookId=null);renderer.domElement.addEventListener('pointercancel',()=>lookId=null);
addEventListener('keydown',e=>{if(e.code==='Space')shoot();if(e.code==='KeyW')moveY=-1;if(e.code==='KeyS')moveY=1;if(e.code==='KeyA')moveX=-1;if(e.code==='KeyD')moveX=1});
addEventListener('keyup',e=>{if(['KeyW','KeyS'].includes(e.code))moveY=0;if(['KeyA','KeyD'].includes(e.code))moveX=0});
function tick(){requestAnimationFrame(tick);const dt=Math.min(clock.getDelta(),.04);if(playing){const forward=new THREE.Vector3(-Math.sin(yaw),0,-Math.cos(yaw));const right=new THREE.Vector3(Math.cos(yaw),0,-Math.sin(yaw));const move=forward.multiplyScalar(-moveY).add(right.multiplyScalar(moveX));if(move.lengthSq()>0){move.normalize();player.position.addScaledVector(move,dt*5);player.rotation.y=Math.atan2(move.x,move.z)}player.position.x=THREE.MathUtils.clamp(player.position.x,-31,31);player.position.z=THREE.MathUtils.clamp(player.position.z,-30,30);
bots.forEach((b,i)=>{if(!b.userData.alive)return;b.userData.phase+=dt;const d=player.position.distanceTo(b.position);if(d>4){b.position.x+=Math.sin(b.userData.phase*.7+i)*dt*.7;b.position.z+=Math.cos(b.userData.phase*.6+i)*dt*.7}else{health=Math.max(0,health-dt*2);healthEl.textContent=Math.round(health)}b.lookAt(player.position.x,0,player.position.z)});
for(let i=bullets.length-1;i>=0;i--){const q=bullets[i];q.mesh.position.addScaledVector(q.dir,dt*28);q.life-=dt;let hit=false;for(const b of bots){if(b.userData.alive&&q.mesh.position.distanceTo(b.position.clone().add(new THREE.Vector3(0,1,0)))<.9){b.userData.hp--;if(b.userData.hp<=0){b.userData.alive=false;scene.remove(b);remainingEl.textContent=bots.filter(x=>x.userData.alive).length}hit=true;break}}if(hit||q.life<=0){scene.remove(q.mesh);bullets.splice(i,1)}}
if(bots.every(b=>!b.userData.alive)){message.textContent='MISSÃO CONCLUÍDA!';message.style.color='#ffe08a';playing=false;controls.style.display='none'}
if(health<=0){message.textContent='VOCÊ FOI ELIMINADO';playing=false;controls.style.display='none'}
}updateCamera();renderer.render(scene,camera)}
addEventListener('resize',()=>{camera.aspect=innerWidth/innerHeight;camera.updateProjectionMatrix();renderer.setSize(innerWidth,innerHeight)});
updateCamera();tick();loading.style.display='none';