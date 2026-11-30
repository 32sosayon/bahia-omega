'use strict';
const canvas=document.querySelector('canvas'), ctx=canvas.getContext('2d');
const keys=new Set(), patterns=Object.values(ATLAS), tile=160;
const colors={LA:'#88614e',SF:'#537986',vegas:'#945d78',country:'#586f58'};
const roofs=new Image(); roofs.src='gtasa_roof.png';
let x=76,y=76,heading=0,speed=0,deliveries=0,goal={x:396,y:76},last=0;
const mission=document.querySelector('#mission');
function hash(i,j){let n=Math.imul(i,73856093)^Math.imul(j,19349663);return (Math.imul(n^(n>>>16),2246822519)>>>0);}
function sector(i,j){return ATLAS[[i,j]] || patterns[hash(i,j)%patterns.length];}
function buildings(i,j){
  return sector(i,j).lots.map(([a,b,h])=>({x:i*tile+a*5-14,y:j*tile+b*5-14,w:28,h:28,height:h}));
}
function blocked(px,py){
  const i=Math.round(px/tile),j=Math.round(py/tile);
  return buildings(i,j).some(b=>px>b.x-7&&px<b.x+b.w+7&&py>b.y-7&&py<b.y+b.h+7);
}
function update(dt){
  const down=(a,b)=>Number(keys.has(a)||keys.has(b));
  const gas=down('KeyW','ArrowUp')-down('KeyS','ArrowDown');
  speed+=gas*145*dt;
  speed*=Math.exp(-dt*(keys.has('Space')?7:gas?0.45:1.8));
  speed=Math.max(-70,Math.min(205,speed));
  heading+=(down('KeyD','ArrowRight')-down('KeyA','ArrowLeft'))*Math.sign(speed)*Math.min(Math.abs(speed)/35,1)*2.7*dt;
  const nx=x+Math.cos(heading)*speed*dt,ny=y+Math.sin(heading)*speed*dt;
  if(blocked(nx,ny)) speed*=-0.28; else {x=nx;y=ny;}
  if(Math.hypot(goal.x-x,goal.y-y)<21){
    deliveries++; const seed=hash(Math.round(x),deliveries);
    goal={x:goal.x+tile*(seed%2?1:-1)*(2+seed%4),y:goal.y+tile*((seed>>>5)%5-2)};
  }
  mission.textContent='Antena '+(deliveries+1)+'　·　'+Math.round(Math.hypot(goal.x-x,goal.y-y)/5)+' m　·　'+deliveries+' señales emitidas';
}
function rect(color,x,y,w,h){ctx.fillStyle=color;ctx.fillRect(x,y,w,h);}
function draw(t){
  const w=innerWidth,h=innerHeight;
  if(canvas.width!==w||canvas.height!==h){canvas.width=w;canvas.height=h;}
  ctx.setTransform(1,0,0,1,w/2-x,h/2-y);
  rect('#23303a',x-w/2,y-h/2,w,h);
  for(let i=Math.floor((x-w/2)/tile)-1;i<=Math.ceil((x+w/2)/tile)+1;i++)
    for(let j=Math.floor((y-h/2)/tile)-1;j<=Math.ceil((y+h/2)/tile)+1;j++){
      const a=i*tile,b=j*tile,s=sector(i,j);
      rect('#737f7b',a-64,b-64,128,128);rect('#364c4b',a-60,b-60,120,120);
      for(let k=-70;k<75;k+=30){rect('#b4a273',a+k,b+79,15,2);rect('#b4a273',a+79,b+k,2,15);}
      for(const lot of buildings(i,j)){
        const {x:u,y:v,w:lw,h:lh,height}=lot;
        rect('#1d3036',u+4,v+6,lw,lh);rect(colors[s.area],u,v,lw,lh);
        if(roofs.naturalWidth){ctx.globalAlpha=.34;ctx.drawImage(roofs,u+2,v+2,lw-4,lh-4);ctx.globalAlpha=1;}
        rect('#eacf99',u,v,lw,2);rect('#33434f',u+5,v+6,7,5);
        for(let n=4;n<lw-3;n+=7)rect(height%2?'#ffae70':'#8dd9db',u+n,v+lh-2,3,2);
      }
    }
  ctx.strokeStyle='#78ffe2';ctx.lineWidth=3;ctx.beginPath();ctx.arc(goal.x,goal.y,14+4*Math.sin(t/220),0,Math.PI*2);ctx.stroke();
  ctx.save();ctx.translate(x,y);ctx.rotate(heading);
  rect('#08151b',-13,-7,26,15);rect('#f5844e',-12,-6,24,12);rect('#213f50',-5,-5,10,10);
  rect('#fff2b8',9,-5,3,3);rect('#fff2b8',9,3,3,3);ctx.restore();
  ctx.save();ctx.translate(x,y);ctx.rotate(Math.atan2(goal.y-y,goal.x-x));
  ctx.fillStyle='#82ffe0';ctx.beginPath();ctx.moveTo(39,0);ctx.lineTo(30,-4);ctx.lineTo(30,4);ctx.fill();ctx.restore();
}
function frame(t){update(Math.min((t-last)/1000,.04));draw(t);last=t;requestAnimationFrame(frame);}
addEventListener('keydown',e=>{if(['ArrowUp','ArrowDown','ArrowLeft','ArrowRight','Space'].includes(e.code))e.preventDefault();keys.add(e.code);});
addEventListener('keyup',e=>keys.delete(e.code));addEventListener('blur',()=>keys.clear());requestAnimationFrame(frame);

if(matchMedia('(pointer: coarse)').matches){
  const pad=document.querySelector('#pad');
  for(const [label,key] of [['◀','KeyA'],['▲','KeyW'],['▼','KeyS'],['▶','KeyD']]){
    const b=document.createElement('button');b.textContent=label;b.style.cssText='touch-action:none;font-size:24px;padding:10px';
    b.onpointerdown=e=>{b.setPointerCapture(e.pointerId);keys.add(key);};
    b.onlostpointercapture=()=>keys.delete(key);pad.append(b);
  }
}