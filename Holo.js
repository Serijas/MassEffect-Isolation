// Holographic look for the game's windows. Used together with Holo.css.
//
// A page needs <canvas id="holo_back"></canvas>, <div id="holo_lines"></div> and
// the class "holo" on every element that should look like a pane of glowing
// glass. <canvas id="holo_side"></canvas> becomes the interface block with the
// dial and the rising code, placed on the right by <html class="deck">.
// <html class="hud"> is for panels beside the game: no beams, but a soft light
// that rises from the projector below the player's hands. Fewer pictures, too.
// A pane with data-layers becomes several displays floating above each other.
// <html data-rest="1"> is for a panel that is always open: its light only moves while
// the mouse is on it, then stops and fades away, like the one of a layered panel.
// Nothing is drawn after that, so it costs a player in a fight nothing.
// <html data-rest="always"> never moves at all, not even with the mouse on it.
// startHolo() switches everything on.
//
// The panes only change with the layout, so they are drawn once and kept. Only
// the light, the dust and the interface block move, at 25 pictures a second.
var holo={pictureTime:40,busyUntil:0};

function startHolo(){
  holo.back=document.getElementById('holo_back');
  holo.side=document.getElementById('holo_side');
  holo.still=document.createElement('canvas');
  holo.isHud=document.documentElement.classList.contains('hud');
  if(holo.isHud) holo.pictureTime=100;
  holo.rests=document.documentElement.dataset.rest==='1';
  holo.isStill=document.documentElement.dataset.rest==='always';
  if(holo.rests) holo.pictureTime=40;
  // The player's own switch in the Interface Style window.
  setCalm('__HOLO_MOVES__'==='0');

  holo.dust=[];
  for(var i=0;i<46;i++) holo.dust.push({x:Math.random(),y:Math.random(),size:Math.random()*1.3+.4,speed:Math.random()*.012+.004,phase:Math.random()*6.3});
  // Left to right: this very code, the colors in use, and the code as bytes.
  holo.source=holo.side?readSource():'';
  holo.code=!holo.side?[]:[new HoloCode(13,10,sourceLines),new HoloCode(9,9,colorLines),new HoloCode(18,9,byteLines)];
  var watcher=new ResizeObserver(changeHolo);
  document.querySelectorAll('.holo').forEach(function(pane){watcher.observe(pane);});
  window.addEventListener('resize',changeHolo);
  // Only when panes move along. A new chat line scrolls inside its pane.
  document.addEventListener('scroll',function(event){if(event.target.querySelector('.holo')) changeHolo();},true);
  document.fonts.ready.then(function(){holo.fonts=true;changeHolo();});
  if(window.setTheme){
    var setColors=window.setTheme;
    window.setTheme=function(json){
      setColors(json);
      setCalm(JSON.parse(json).holo_moves==='0');
      window.dispatchEvent(new Event('holotheme'));
      changeHolo();
    };
  }
  changeHolo();
  requestAnimationFrame(playHolo);
}
function changeHolo(){holo.isOld=true;}
function setCalm(isCalm){
  if(holo.calm&&!isCalm) lean.left=performance.now();
  holo.calm=isCalm;
  document.documentElement.classList.toggle('calm',isCalm);
}

// ---- Colors: always the player's own interface style

function holoColors(){
  var theme=getComputedStyle(document.documentElement);
  function read(key){
    var hex=theme.getPropertyValue('--'+key).trim();
    return [1,3,5].map(function(i){return parseInt(hex.substr(i,2),16);});
  }
  function mix(a,b,part){return a.map(function(v,i){return Math.round(v+(b[i]-v)*part);});}
  var accent=read('accent'),bold=read('bold');
  return {shell:read('shell'),panel:read('panel'),accent:accent,hot:mix(accent,bold,.55),white:mix(bold,[255,255,255],.4),text:read('italic'),
    glass:{panel:read('panel'),chat_bg:read('chat_bg')}};
}
function shade(color,alpha){return 'rgba('+color.join(',')+','+alpha+')';}

// Fits a canvas to its place on the page, sharp on high resolution screens too.
function fitCanvas(canvas,width,height){
  var scale=Math.min(2,window.devicePixelRatio||1);
  if(canvas.width!==Math.round(width*scale)||canvas.height!==Math.round(height*scale)){
    canvas.width=Math.round(width*scale);canvas.height=Math.round(height*scale);
  }
  var pen=canvas.getContext('2d');
  pen.setTransform(scale,0,0,scale,0,0);
  return pen;
}

// ---- A pane of glass

function paneShape(pen,x,y,w,h,inset){
  var a=Math.min(14,h/3),b=Math.min(24,h/2.4);
  x+=inset;y+=inset;w-=inset*2;h-=inset*2;
  pen.beginPath();
  pen.moveTo(x+a,y);pen.lineTo(x+w-a*.5,y);pen.lineTo(x+w,y+a*.5);
  pen.lineTo(x+w,y+h-b);pen.lineTo(x+w-b,y+h);
  pen.lineTo(x+a*.5,y+h);pen.lineTo(x,y+h-a*.5);pen.lineTo(x,y+a);
  pen.closePath();
}
function drawPane(pen,x,y,w,h,c,glassColor,thickness){
  pen.save();
  paneShape(pen,x,y,w,h,0);
  // Dark enough to read on, brighter towards the edges like curved glass.
  pen.fillStyle=glassColor?shade(glassColor,thickness||.82):shade(c.shell,.62);pen.fill();
  var glass=holo.isHud?pen.createLinearGradient(0,y+h,0,y):pen.createLinearGradient(x,y,x+w*.35,y+h);
  if(holo.isHud){
    var low=holo.isAbove?.17:.27;
    glass.addColorStop(0,shade(c.accent,low));glass.addColorStop(.4,shade(c.accent,low*.45));glass.addColorStop(1,shade(c.accent,.05));
  }
  else{
    glass.addColorStop(0,shade(c.accent,.36));glass.addColorStop(.35,shade(c.accent,.12));
    glass.addColorStop(.75,shade(c.accent,.08));glass.addColorStop(1,shade(c.accent,.28));
  }
  pen.fillStyle=glass;pen.fill();
  pen.save();
  pen.clip();
  // Facets: slanted planes that catch a little more light.
  (holo.isHud?[]:[[.52,.70,.045],[.73,.78,.075],[.80,1.02,.03]]).forEach(function(facet){
    pen.beginPath();
    pen.moveTo(x+w*facet[0],y);pen.lineTo(x+w*facet[1],y);
    pen.lineTo(x+w*facet[1]-h*.45,y+h);pen.lineTo(x+w*facet[0]-h*.45,y+h);
    pen.closePath();
    pen.fillStyle=shade(c.hot,facet[2]);pen.fill();
  });
  // The glow of the edge, seen from the inside.
  paneShape(pen,x,y,w,h,0);
  pen.shadowColor=shade(c.accent,1);pen.shadowBlur=22;
  pen.strokeStyle=shade(c.accent,.75);pen.lineWidth=2;pen.stroke();pen.stroke();
  pen.restore();
  // The edge: a wide soft halo, then a thin hot line, brightest at two corners.
  paneShape(pen,x,y,w,h,0);
  pen.shadowColor=shade(c.accent,.9);pen.shadowBlur=14;
  pen.strokeStyle=shade(c.accent,.8);pen.lineWidth=1.4;pen.stroke();
  pen.shadowBlur=0;
  var edge=pen.createLinearGradient(x,y,x+w,y+h);
  edge.addColorStop(0,shade(c.white,.95));edge.addColorStop(.16,shade(c.hot,.5));
  edge.addColorStop(.5,shade(c.hot,.16));edge.addColorStop(.86,shade(c.hot,.55));edge.addColorStop(1,shade(c.white,.95));
  pen.strokeStyle=edge;pen.lineWidth=1;pen.stroke();
  if(h>70){
    paneShape(pen,x,y,w,h,4.5);
    pen.setLineDash([w*.22,w*.5,34,18]);
    pen.strokeStyle=shade(c.hot,.32);pen.stroke();pen.setLineDash([]);
    pen.fillStyle=shade(c.white,.9);
    pen.shadowColor=shade(c.hot,1);pen.shadowBlur=8;
    pen.fillRect(x+18,y-1,26,2);pen.fillRect(x+w-1,y+h*.3,2,18);
  }
  pen.restore();
}

// ---- Everything that stands still

function drawStill(c){
  var w=innerWidth,h=innerHeight,pen=fitCanvas(holo.still,w,h);
  pen.fillStyle=shade(c.shell,1);pen.fillRect(0,0,w,h);
  pen.fillStyle='rgba(0,0,0,.35)';pen.fillRect(0,0,w,h);
  var light=holo.isHud?pen.createLinearGradient(0,h,0,0):pen.createRadialGradient(holo.x,holo.y,0,holo.x,holo.y,Math.max(w,h)*.95);
  light.addColorStop(0,shade(c.accent,.5));light.addColorStop(.25,shade(c.accent,.2));light.addColorStop(1,shade(c.accent,0));
  pen.fillStyle=light;pen.fillRect(0,0,w,h);
  // Circuit lines. The same start number gives the same pattern every time.
  var seed=7;
  function chance(){seed=(seed*16807)%2147483647;return seed/2147483647;}
  pen.lineWidth=1;
  for(var i=0;i<(holo.isHud?22:70);i++){
    var x=Math.round(chance()*w/16)*16+.5,y=Math.round(chance()*h/16)*16+.5,right=chance()<.5?1:-1;
    pen.strokeStyle=shade(c.hot,.05+chance()*.11);
    pen.beginPath();pen.moveTo(x,y);
    x+=right*(32+Math.round(chance()*7)*16);pen.lineTo(x,y);
    var turn=(chance()<.5?1:-1)*16*Math.ceil(chance()*3);
    x+=right*Math.abs(turn);y+=turn;pen.lineTo(x,y);
    x+=right*(16+Math.round(chance()*5)*16);pen.lineTo(x,y);pen.stroke();
    pen.strokeRect(x-2,y-2,4,4);
  }
  document.querySelectorAll('.holo').forEach(function(pane){
    var place=pane.getBoundingClientRect(),room=pane.closest('main');
    if(!place.width||!place.height||place.bottom<0||place.top>h||pane.dataset.layers) return;
    pen.save();
    if(room&&room!==pane){
      // Panes that are scrolled away must not shine through the footer.
      var view=room.getBoundingClientRect();
      pen.beginPath();pen.rect(view.left-20,view.top-20,view.width+40,view.height+20);pen.clip();
    }
    drawPane(pen,place.left+.5,place.top+.5,place.width-1,place.height-1,c,c.glass[pane.dataset.glass]);
    pen.restore();
  });
}

// ---- Everything that moves

function playHolo(now){
  requestAnimationFrame(playHolo);
  // Smooth while the layers follow the mouse, otherwise sparing.
  var wait=holo.layers||now<holo.busyUntil||isWaiting()?40:holo.pictureTime;
  if(document.hidden||(holo.last&&now-holo.last<wait-4)) return;
  if((holo.calm||holo.isStill||isAsleep(now))&&holo.last&&!holo.isOld) return;
  var passed=holo.last?Math.min(.2,(now-holo.last)/1000):0;
  // The clock on the wall, so a window that is rebuilt goes on where it was.
  var time=Date.now()%1e8/1000;
  holo.last=now;
  var sideView=holo.side?holo.side.getBoundingClientRect():null;
  if(holo.isOld){
    holo.isOld=false;
    holo.colors=holoColors();
    // The light comes out of the dial, or from the top right without one.
    var hasSide=sideView&&sideView.width>0;
    holo.x=hasSide?sideView.left+sideView.width/2:innerWidth*.92;
    holo.y=hasSide?sideView.top+sideView.width*.46:0;
    // data-light="far": another panel lies between this one and the projector.
    holo.isAbove=document.documentElement.dataset.light==='far';
    if(holo.isHud) holo.shaft=drawShaft(holo.colors);
    drawStill(holo.colors);
    buildLayers(holo.colors);
    // The code only needs new line breaks for another width or font, see draw below.
    holo.code.forEach(function(code){if(code.read===colorLines) code.lines=null;});
  }
  // How far everything moves on. A panel with layers slows down without the mouse.
  var flow=passed;
  if(holo.layers||holo.rests){wakeLayers(now,passed,time);time=lean.clock;flow=passed*lean.power;}
  var c=holo.colors,w=innerWidth,h=innerHeight,pen=fitCanvas(holo.back,w,h);
  pen.globalCompositeOperation='copy';
  pen.drawImage(holo.still,0,0,w,h);
  pen.globalCompositeOperation='lighter';
  if(holo.isHud) drawRise(pen,w,h,time);
  // Slow beams, fanning out from the light.
  else [[2.62,.050],[2.86,.028],[3.06,.060],[3.33,.034],[2.36,.040]].forEach(function(beam,i){
    var angle=beam[0]+Math.sin(time*.13+i*1.9)*.035,length=w*1.1;
    var strength=.10+.05*Math.sin(time*.5+i*2.3);
    var fade=pen.createRadialGradient(holo.x,holo.y,40,holo.x,holo.y,length);
    fade.addColorStop(0,shade(c.hot,strength));fade.addColorStop(.5,shade(c.accent,strength*.5));fade.addColorStop(1,shade(c.accent,0));
    pen.fillStyle=fade;
    pen.beginPath();pen.moveTo(holo.x,holo.y);
    pen.lineTo(holo.x+Math.cos(angle-beam[1])*length,holo.y+Math.sin(angle-beam[1])*length);
    pen.lineTo(holo.x+Math.cos(angle+beam[1])*length,holo.y+Math.sin(angle+beam[1])*length);
    pen.fill();
  });
  holo.dust.forEach(function(speck){
    speck.y-=speck.speed*flow;
    if(speck.y<0) speck.y=1;
    pen.fillStyle=shade(c.hot,(.22+.2*Math.sin(time*.8+speck.phase))*glowPart());
    pen.fillRect(speck.x*w+Math.sin(time*.3+speck.phase)*6,speck.y*h,speck.size,speck.size);
  });
  pen.globalCompositeOperation='source-over';
  if(holo.layers) drawLayers(pen,time,passed);
  if(sideView&&sideView.width) drawSide(sideView.width,sideView.height,time,passed,c);
}

// One shaft of light without any edge: bright below, gone at the top.
function drawShaft(c){
  var shaft=document.createElement('canvas'),pen=shaft.getContext('2d');
  shaft.width=128;shaft.height=256;
  var across=pen.createLinearGradient(0,0,128,0),up=pen.createLinearGradient(0,256,0,0);
  for(var i=0;i<=16;i++){
    var part=i/16,side=Math.cos((part-.5)*Math.PI);
    across.addColorStop(part,shade(c.hot,side*side));
    up.addColorStop(part,'rgba(0,0,0,'+(1-part)*(1-part)+')');
  }
  pen.fillStyle=across;pen.fillRect(0,0,128,256);
  pen.globalCompositeOperation='destination-in';
  pen.fillStyle=up;pen.fillRect(0,0,128,256);
  return shaft;
}
// Wide, faint shafts that lean apart a little and breathe very slowly.
function drawRise(pen,w,h,time){
  [[.10,.32,-.13],[.36,.38,-.04],[.65,.35,.04],[.91,.32,.13]].forEach(function(ray,i){
    var width=w*ray[1],height=h*(1.05+.08*Math.sin(time*.21+i*1.7));
    pen.save();
    pen.globalAlpha=glowPart()*(holo.isAbove?.10:.18)*(1+.3*Math.sin(time*.33+i*2.1));
    pen.translate(w*ray[0]+Math.sin(time*.11+i*1.3)*w*.015,h);
    pen.rotate(ray[2]);
    pen.drawImage(holo.shaft,-width/2,-height,width,height+h*.1);
    pen.restore();
  });
}

// ---- Layers: glass displays above each other, which together seem to stand out

// A color further from (part<0) or closer to (part>0) the brightest color nearby:
// orange goes to red in the back and yellow in front, blue to deep blue and cyan.
function depthColor(rgb,part,light){
  var r=rgb[0]/255,g=rgb[1]/255,b=rgb[2]/255,high=Math.max(r,g,b),low=Math.min(r,g,b),range=high-low,hue=0;
  if(range) hue=high===r?((g-b)/range+6)%6:high===g?(b-r)/range+2:(r-g)/range+4;
  hue*=60;
  var goal=hue>=120&&hue<300?180:hue>=300?420:60,way=goal-hue;
  hue+=(way<0?-1:1)*(part>0?Math.min(part,Math.abs(way)):part);
  var strength=range?Math.min(1,range/(1-Math.abs(high+low-1)+.001)*1.1):0,reach=strength*Math.min(light,1-light);
  return [0,8,4].map(function(n){
    var k=(n+hue/30+12)%12;
    return Math.round(255*(light-reach*Math.max(-1,Math.min(k-3,9-k,1))));
  });
}
function buildLayers(c){
  var pane=document.querySelector('[data-layers]');
  holo.layers=null;
  if(!pane) return;
  var place=pane.getBoundingClientRect(),x=place.left,y=place.top,w=place.width,h=place.height;
  if(w<60||h<60) return;
  var far=depthColor(c.accent,-13,.40),near=depthColor(c.accent,17,.60),seed=11;
  function chance(){seed=(seed*16807)%2147483647;return seed/2147483647;}
  function layer(draw){
    var canvas=document.createElement('canvas'),pen=fitCanvas(canvas,innerWidth,innerHeight);
    draw(pen);
    return canvas;
  }
  function box(pen,bx,by,bw,bh,color,fill,edge){
    paneShape(pen,bx,by,bw,bh,0);
    pen.fillStyle=shade(color,fill);pen.fill();
    pen.strokeStyle=shade(color,edge);pen.lineWidth=1;pen.stroke();
  }
  // Rows of tiny dashes, like writing too small to read.
  function table(pen,bx,by,bw,bh,color){
    for(var row=by;row<by+bh-2;row+=6) for(var spot=bx;spot<bx+bw-4;){
      var length=Math.min(3+chance()*13,bx+bw-spot);
      pen.fillStyle=shade(color,.18+chance()*.45);pen.fillRect(spot,row,length,2);
      spot+=length+3+chance()*5;
    }
  }
  // The instrument with the control ring, below the first row of buttons.
  var iw=Math.min(w*.64,(h-88)*2),ih=Math.min(h-88,iw/1.8);
  iw=Math.min(iw,ih*2);
  var ix=x+w-iw-34,iy=y+h-ih-26,hasRing=ih>90,cx=ix+iw/2,cy=iy+ih/2,size=ih*.41;
  var back=layer(function(pen){
    pen.filter='blur(.7px)';
    box(pen,x-9,y+9,w,h-2,far,.10,.55);
    if(!hasRing) return;
    box(pen,ix-iw*.05,iy-ih*.07,iw*.98,ih*1.08,far,.20,.8);
    // Smaller displays that stick out at both sides.
    [[-.15,.10,.17,.30],[-.13,.47,.15,.36],[.93,.02,.13,.27],[.30,-.17,.24,.2]].forEach(function(part){
      var bx=ix+iw*part[0],by=iy+ih*part[1],bw=iw*part[2],bh=ih*part[3];
      box(pen,bx,by,bw,bh,far,.26,.95);
      pen.strokeStyle=shade(far,.8);pen.strokeRect(bx+bw*.22,by+bh*.24,bw*.34,bh*.5);
      pen.fillStyle=shade(far,.7);pen.fillRect(bx+bw*.32,by+bh*.38,bw*.14,bh*.22);
      for(var i=0;i<4;i++) pen.fillRect(bx+bw*.66,by+bh*(.26+i*.13),bw*.2,2);
    });
    [[.30,6],[.24,2],[.19,1]].forEach(function(line){
      pen.beginPath();pen.arc(ix+iw*.97,iy+ih*.72,ih*line[0],-1.2,2.1);
      pen.lineWidth=line[1];pen.strokeStyle=shade(far,.75);pen.stroke();
    });
  });
  var middle=layer(function(pen){
    drawPane(pen,x+.5,y+.5,w-1,h-1,c,c.glass[pane.dataset.glass],.5);
  });
  // The instrument on the glass is a picture of its own, because it can fade away.
  var instrument=layer(function(pen){
    if(!hasRing) return;
    box(pen,ix,iy,iw,ih,c.accent,.13,.75);
    box(pen,ix+iw*.035,iy+ih*.16,iw*.23,ih*.64,c.accent,.12,.5);
    box(pen,ix+iw*.735,iy+ih*.16,iw*.23,ih*.64,c.accent,.12,.5);
    table(pen,ix+iw*.055,iy+ih*.24,iw*.17,ih*.48,c.hot);
    table(pen,ix+iw*.765,iy+ih*.24,iw*.17,ih*.48,c.hot);
    pen.strokeStyle=shade(c.accent,.35);
    for(var row=iy+8;row<iy+ih-6;row+=9){pen.beginPath();pen.moveTo(ix+iw*.29,row);pen.lineTo(ix+iw*.71,row);pen.stroke();}
  });
  var front=layer(function(pen){
    if(!hasRing) return;
    pen.shadowColor=shade(c.accent,1);pen.shadowBlur=9;
    // Bright brackets around the instrument, larger than its glass.
    var l=ix-7,t=iy-6,r=ix+iw+7,b=iy+ih+6,arm=ih*.17;
    pen.strokeStyle=shade(near,.85);pen.lineWidth=2;
    [[l,t,1,1],[r,t,-1,1],[l,b,1,-1],[r,b,-1,-1]].forEach(function(corner){
      pen.beginPath();
      pen.moveTo(corner[0],corner[1]+corner[3]*arm);pen.lineTo(corner[0],corner[1]+corner[3]*9);
      pen.lineTo(corner[0]+corner[2]*9,corner[1]);pen.lineTo(corner[0]+corner[2]*arm*1.5,corner[1]);pen.stroke();
    });
    // Three keys beside the ring, a scale at the left edge, vents on top.
    pen.fillStyle=shade(near,.8);
    [[-.31,.17],[-.10,.20],[.13,.15]].forEach(function(key,i){
      pen.beginPath();
      var kx=cx+size*(1.02-(i===0?.10:0)),ky=cy+ih*key[0],kw=ih*.15,kh=ih*key[1];
      pen.moveTo(kx,ky);pen.lineTo(kx+kw,ky);pen.lineTo(kx+kw,ky+kh-7);pen.lineTo(kx+kw-7,ky+kh);pen.lineTo(kx,ky+kh);pen.fill();
    });
    pen.fillStyle=shade(near,.7);
    for(var i=0;i<22;i++) pen.fillRect(ix-1,iy+ih*.24+i*ih*.024,i%5?5+chance()*7:17,2);
    for(i=0;i<9;i++) pen.fillRect(cx-ih*.17+i*ih*.04,iy-2,ih*.022,ih*.045);
    pen.fillStyle=shade(near,.45);
    for(i=0;i<5;i++) pen.fillRect(ix+iw*.31+i*iw*.08,iy+ih-7,iw*.05,3);
  });
  // Buttons that reach the instrument matter more than the picture.
  var isCovered=[].some.call(pane.querySelectorAll('button'),function(button){
    var spot=button.getBoundingClientRect();
    return spot.bottom>iy-4&&spot.right>ix;
  });
  holo.layers={back:back,middle:middle,instrument:instrument,front:front,near:near,far:far,hasRing:hasRing,x:cx,y:cy,size:size,strength:isCovered?.22:1};
}
// The whole stack leans a few pixels towards the mouse.
var lean={x:0,y:0,toX:0,toY:0,arc:null,moved:0,over:null,wait:0,press:-9999,open:0,ticks:0,back:0,backSpeed:.16,
  isInside:false,left:-9999,power:0,shown:0,clock:null};
// Without the mouse the hologram of a layered panel runs down quickly. After a few
// seconds it fades away, only the glass and the buttons stay. The mouse brings it back.
// It starts hidden.
// A mouse that lies still on the panel counts as gone after the same time.
var layerTimes={stay:5000,fadeOut:.9,fadeIn:.35};
// How much of the moving light is there right now.
function glowPart(){return holo.isStill?0:holo.layers||holo.rests?lean.shown:1;}
function isShown(now){return holo.calm||lean.isInside||now-lean.left<layerTimes.stay;}
function isAsleep(now){
  return !!(holo.layers||holo.rests)&&!lean.isInside&&now>=holo.busyUntil&&!lean.power&&lean.shown===(isShown(now)?1:0);
}
function wakeLayers(now,passed,time){
  if(lean.clock===null) lean.clock=time;
  if(lean.isInside&&now-lean.moved>layerTimes.stay){
    lean.isInside=false;lean.over=null;lean.toX=lean.toY=0;
    lean.left=now-layerTimes.stay+1500;
  }
  lean.power+=((lean.isInside?1:0)-lean.power)*Math.min(1,passed*(lean.isInside?6:3));
  if(!lean.isInside&&lean.power<.01) lean.power=0;
  lean.shown=holo.calm?1:isShown(now)?Math.min(1,lean.shown+passed/layerTimes.fadeIn):Math.max(0,lean.shown-passed/layerTimes.fadeOut);
  lean.clock+=passed*lean.power;
}
function enterLayers(){
  if(lean.isInside) return;
  // The time asleep does not count as one long step.
  if(isAsleep(performance.now())) holo.last=performance.now()-40;
  lean.isInside=true;
}
// The mouse rests on a button. After a while without any movement that ends.
function isWaiting(){return !!lean.over&&!holo.calm&&performance.now()-lean.moved<15000;}
document.addEventListener('mouseover',function(event){
  lean.over=event.target.closest?event.target.closest('button'):null;
  lean.moved=performance.now();
});
document.addEventListener('click',function(event){
  if(!holo.layers||holo.calm||!event.target.closest('button')) return;
  enterLayers();
  lean.press=lean.moved=performance.now();holo.busyUntil=lean.press+2500;
},true);
window.addEventListener('blur',function(){lean.over=null;});
document.addEventListener('mousemove',function(event){
  if(!(holo.layers||holo.rests)||holo.calm) return;
  enterLayers();
  lean.moved=performance.now();
  lean.toX=event.clientX/innerWidth*2-1;lean.toY=event.clientY/innerHeight*2-1;
  holo.busyUntil=performance.now()+900;
});
document.documentElement.addEventListener('mouseleave',function(){
  lean.over=null;lean.toX=lean.toY=0;holo.busyUntil=performance.now()+900;
  lean.isInside=false;lean.left=performance.now();
});
function drawLayers(pen,time,passed){
  var stack=holo.layers,w=innerWidth,h=innerHeight,c=holo.colors,ease=holo.calm?1:Math.min(1,passed*5);
  var seen=stack.strength*lean.shown,flow=passed*lean.power;
  if(holo.calm) lean.toX=lean.toY=0;
  lean.x+=(lean.toX-lean.x)*ease;lean.y+=(lean.toY-lean.y)*ease;
  var dx=lean.x+(holo.calm?0:.22*Math.sin(time*.23)),dy=lean.y+(holo.calm?0:.22*Math.sin(time*.17+1));
  document.documentElement.style.setProperty('--lean_x',(dx*2.5).toFixed(2)+'px');
  document.documentElement.style.setProperty('--lean_y',(dy*2).toFixed(2)+'px');
  // Waiting for the click: everything runs a little faster.
  lean.wait+=((isWaiting()?1:0)-lean.wait)*ease;
  lean.ticks+=flow*(.09+.5*lean.wait);
  // A click turns the circle in the back around, then it calms down again.
  var since=(performance.now()-lean.press)/1000,isPressed=since<.75;
  lean.open+=((isPressed?1:0)-lean.open)*Math.min(1,passed*(isPressed?9:3));
  lean.backSpeed+=((isPressed?-3.2:.16+.2*lean.wait)-lean.backSpeed)*Math.min(1,passed*(isPressed?10:2.5));
  lean.back+=lean.backSpeed*flow;
  function put(picture,depth,alpha){
    pen.globalAlpha=alpha*seen;
    pen.drawImage(picture,dx*depth,dy*depth*.7,w,h);
  }
  pen.save();
  pen.globalCompositeOperation='lighter';
  put(stack.back,-7,.85);put(stack.back,-12,.3);
  pen.globalCompositeOperation='source-over';
  pen.globalAlpha=1;pen.drawImage(stack.middle,0,0,w,h);
  if(!lean.shown){pen.restore();return;}
  pen.globalAlpha=lean.shown;pen.drawImage(stack.instrument,0,0,w,h);
  pen.globalCompositeOperation='lighter';
  if(stack.hasRing){
    pen.globalAlpha=seen;drawBackRing(pen,stack.x-dx*5,stack.y-dy*3.5,stack,since,c);
    // Every bright part has a weaker twin slightly behind it.
    pen.globalAlpha=.28*seen;drawRing(pen,stack.x+dx*2-4,stack.y+dy*1.4+3,stack,time,passed,c);
    pen.globalAlpha=seen;drawRing(pen,stack.x+dx*6,stack.y+dy*4.2,stack,time,0,c);
    pen.translate(5,-4);put(stack.front,9,.74);
    pen.translate(-9,6);put(stack.front,3,.25);
  }
  pen.restore();
}
// The circle behind the control ring: three pieces that spread when a command runs.
function drawBackRing(pen,x,y,stack,since,c){
  var size=stack.size,open=lean.open,radius=size*(1.19+.09*open),length=2.094*(.84-.22*open);
  function arc(at,from,to,width,color,alpha){
    pen.beginPath();pen.arc(x,y,at,from,to);
    pen.lineWidth=width;pen.strokeStyle=shade(color,alpha);pen.stroke();
  }
  pen.save();
  pen.shadowColor=shade(c.accent,1);pen.shadowBlur=6+8*open;
  for(var i=0;i<3;i++){
    var from=lean.back+i*2.094;
    arc(radius,from,from+length,size*.075,c.accent,.42+.35*open);
    arc(radius+size*.055,from,from+length,1.2,c.hot,.5+.4*open);
    // A bright mark at the head of each piece, small teeth along it.
    arc(radius,from,from+.05,size*.12,stack.near,.65+.3*open);
    for(var n=1;n<8;n++) arc(radius-size*.065,from+length*n/8,from+length*n/8+.02,size*.05,c.hot,.45);
  }
  // The frame of a window opens out of the ring and fades.
  if(since<.7){
    var part=since/.7,grown=1-Math.pow(1-part,3),w=size*(.5+3*grown),h=w*.6;
    paneShape(pen,x-w/2,y-h/2,w,h,0);
    pen.lineWidth=2;pen.strokeStyle=shade(stack.near,.6*(1-part)*(1-part));pen.stroke();
    pen.fillStyle=shade(stack.near,.07*(1-part));pen.fill();
  }
  pen.restore();
}
// The control ring. Its bright part points at the open tab (holo.dial).
function drawRing(pen,x,y,stack,time,passed,c){
  var size=stack.size,near=stack.near,dial=holo.dial||{count:1,active:0},step=6.283/Math.max(3,dial.count),goal=-1.571+dial.active*step;
  if(lean.arc===null||holo.calm) lean.arc=goal;
  if(passed) lean.arc+=(goal-lean.arc)*Math.min(1,passed*4);
  // A soft, uneven flicker while waiting. Kept slow and weak on purpose: never
  // three full flashes a second.
  var flicker=1+lean.wait*(.10+.15*Math.sin(time*11.3)+.10*Math.sin(time*6.7+1)+.05*Math.sin(time*15.1+2));
  function arc(radius,from,to,width,color,alpha){
    pen.beginPath();pen.arc(x,y,radius,from,to);
    pen.lineWidth=width;pen.strokeStyle=shade(color,alpha);pen.stroke();
  }
  function hexagon(radius){
    pen.beginPath();
    for(var i=0;i<6;i++) pen.lineTo(x+Math.cos(i*1.0472)*radius,y+Math.sin(i*1.0472)*radius*.82);
    pen.closePath();
  }
  pen.save();
  pen.shadowColor=shade(c.accent,1);pen.shadowBlur=0;
  arc(size*.83,0,6.284,size*.27,c.accent,.42);
  arc(size*.83,lean.arc-step*.42,lean.arc+step*.42,size*.27,near,.5*flicker);
  // The tab below the mouse already shows where the bright part would go.
  var next=lean.over&&lean.over.dataset.dial;
  if(next&&+next!==dial.active) arc(size*.83,-1.571+next*step-step*.42,-1.571+next*step+step*.42,size*.27,near,.34*lean.wait*flicker);
  // Gaps in the band, then its two bright edges.
  for(var i=0;i<12;i++){
    var angle=i*.5236+.26,cos=Math.cos(angle),sin=Math.sin(angle);
    pen.beginPath();pen.moveTo(x+cos*size*.69,y+sin*size*.69);pen.lineTo(x+cos*size*.97,y+sin*size*.97);
    pen.lineWidth=1.5;pen.strokeStyle=shade(near,.5);pen.stroke();
  }
  pen.shadowBlur=9;
  arc(size*.97,0,6.284,2,near,.8);arc(size*.69,0,6.284,1.5,near,.7);
  pen.shadowBlur=0;
  var turn=lean.ticks;
  for(i=0;i<3;i++) arc(size*1.07,turn+i*2.094,turn+i*2.094+1.1,2.5,near,.6);
  for(i=0;i<36;i++) arc(size*.61,-turn+i*.1745,-turn+i*.1745+.035,i%3?4:8,c.hot,.45);
  // The hexagon in the middle, with a core that breathes slowly.
  pen.shadowBlur=9;
  hexagon(size*.47);pen.lineWidth=2;pen.strokeStyle=shade(near,.75);pen.stroke();
  hexagon(size*.36);pen.lineWidth=size*.07;pen.strokeStyle=shade(near,.78*flicker);pen.stroke();
  hexagon(size*.20);pen.fillStyle=shade(near,(.6+.1*Math.sin(time*1.1))*flicker+.25*lean.open);pen.fill();
  pen.restore();
}

// ---- The interface block

function drawSide(w,h,time,passed,c){
  var pen=fitCanvas(holo.side,w,h),top=w*.94,gap=10,shorter=Number(holo.side.dataset.shorter)||0;
  // Something below the block takes this much from the two small panes, the rest stays.
  var low=Math.min(170,(h+shorter)*.22)-shorter;
  pen.clearRect(0,0,w,h);
  var look=[w,h,c.accent,c.shell,c.hot,c.white].join();
  if(holo.sideSize!==look){
    // The panes of the block are kept as a picture as well.
    holo.sideSize=look;
    holo.sideStill=document.createElement('canvas');
    var still=fitCanvas(holo.sideStill,w,h),half=(w-24-gap)/2;
    holo.places=[[12,top,w-24,h-top-low-gap-14],[12,h-low-14,half,low],[12+half+gap,h-low-14,half,low]];
    holo.places.forEach(function(p){drawPane(still,p[0],p[1],p[2],p[3],c);});
  }
  pen.drawImage(holo.sideStill,0,0,w,h);
  drawDial(pen,w/2,w*.46,w*.36,time,c);
  holo.places.forEach(function(p,i){holo.code[i].draw(pen,p[0]+10,p[1]+9,p[2]-18,p[3]-18,c);});
}

function drawDial(pen,x,y,size,time,c){
  function arc(radius,from,to,width,color,alpha,glow){
    pen.beginPath();pen.arc(x,y,radius,from,to);
    pen.lineWidth=width;pen.strokeStyle=shade(color,alpha);
    pen.shadowColor=shade(c.accent,1);pen.shadowBlur=glow||0;pen.stroke();
  }
  pen.save();
  pen.globalCompositeOperation='lighter';
  var i,turn=time*.12;
  // Outer frame with gaps, then a ring of fine marks turning the other way.
  for(i=0;i<3;i++) arc(size,turn+i*2.094,turn+i*2.094+1.62,2,c.hot,.75,10);
  for(i=0;i<60;i++) arc(size*.9,-turn*1.6+i*.1047,-turn*1.6+i*.1047+.022,i%5?4:8,c.accent,i%5?.55:.95);
  arc(size*.80,0,6.284,1,c.accent,.5);
  for(i=0;i<4;i++) arc(size*.73,-turn*.8+i*1.571,-turn*.8+i*1.571+.5+.25*Math.sin(time*.4+i*2),6,c.accent,.42);
  // Two interlocking rings of light, the heart of an omni-tool.
  [[-.15,.10,.50,1],[.17,-.12,.40,-1]].forEach(function(ring,n){
    pen.save();
    pen.translate(x+size*ring[0],y+size*ring[1]);
    pen.rotate(-.5+.08*Math.sin(time*.3+n));
    [[13,.13,c.accent,18],[7,.32,c.accent,10],[2.4,.9,c.hot,8],[1,.95,c.white,0]].forEach(function(line){
      pen.beginPath();pen.ellipse(0,0,size*ring[2],size*ring[2]*.8,0,0,6.284);
      pen.lineWidth=line[0];pen.strokeStyle=shade(line[2],line[1]);
      pen.shadowColor=shade(c.accent,1);pen.shadowBlur=line[3];pen.stroke();
    });
    pen.shadowBlur=0;
    pen.setLineDash([3,7,14,6]);pen.lineDashOffset=time*7*ring[3];
    pen.beginPath();pen.ellipse(0,0,size*(ring[2]-.09),size*(ring[2]-.09)*.8,0,0,6.284);
    pen.lineWidth=1.5;pen.strokeStyle=shade(c.hot,.7);pen.stroke();
    pen.restore();
  });
  // The core breathes slowly, and shines brighter once the player is ready.
  var power=(document.body.classList.contains('locked')?1:.75)+.08*Math.sin(time*1.3);
  var core=pen.createRadialGradient(x,y,0,x,y,size*.42);
  core.addColorStop(0,shade(c.white,power));core.addColorStop(.2,shade(c.hot,power*.75));core.addColorStop(.5,shade(c.accent,power*.28));core.addColorStop(1,shade(c.accent,0));
  pen.shadowBlur=0;pen.fillStyle=core;
  pen.beginPath();pen.arc(x,y,size*.42,0,6.284);pen.fill();
  pen.restore();
}

// ---- Rising code: the hologram types out how it was made

// Finds Holo.js and Holo.css inside the page they were put into.
function readSource(){
  function cut(kind,first,last){
    var found='';
    document.querySelectorAll(kind).forEach(function(part){
      var text=part.textContent,from=text.indexOf(first),to=text.lastIndexOf(last);
      if(!found&&from>=0&&to>from) found=text.slice(from,to);
    });
    return found;
  }
  return cut('script','// Holographic look','// End of the')+'\n'+cut('style','/* Holographic look','/* End of the');
}
// The code, with long lines broken to fit into the pane.
function sourceLines(pen,width){
  var lines=[];
  holo.source.split('\n').forEach(function(line){
    var text=line.trim(),inset=Math.min(4,(line.length-line.trimStart().length)/2)*6;
    var kind=/^(\/\/|\/\*)/.test(text)?'note':/^(function|var|HoloCode)/.test(text)?'hot':'';
    if(!text) lines.push({text:'',inset:0,kind:''});
    while(text){
      var length=text.length;
      while(length>1&&pen.measureText(text.slice(0,length)).width>width-inset) length--;
      if(length<text.length){
        // Rather break after a space or a sign than inside a word.
        var better=text.slice(0,length).search(/[\s,;(){}+=][^\s,;(){}+=]*$/);
        if(better>length*.4) length=better+1;
      }
      lines.push({text:text.slice(0,length).trimEnd(),inset:inset,kind:kind});
      text=text.slice(length).trimStart();
      if(text&&lines[lines.length-1].inset===inset) inset=Math.min(30,inset+6);
    }
  });
  return lines;
}
function colorLines(){
  var theme=getComputedStyle(document.documentElement),lines=[];
  ['shell','panel','accent','standard','bold','italic','border'].forEach(function(key){
    lines.push({text:key,inset:0,kind:'note'},{text:theme.getPropertyValue('--'+key).trim(),inset:0,kind:'hot'},{text:'',inset:0,kind:''});
  });
  return lines;
}
function byteLines(){
  var lines=[];
  for(var i=0;i<holo.source.length;i+=3){
    var text='';
    for(var k=i;k<i+3&&k<holo.source.length;k++) text+=('0'+(holo.source.charCodeAt(k)&255).toString(16).toUpperCase()).slice(-2)+' ';
    lines.push({text:text.trim(),inset:0,kind:''});
  }
  return lines;
}
function HoloCode(speed,size,read){
  this.speed=speed;this.size=size;this.step=size+6;this.read=read;this.lines=null;
}
HoloCode.prototype.draw=function(pen,x,y,w,h,c){
  pen.save();
  pen.font=this.size+'px '+getComputedStyle(document.body).fontFamily;
  pen.textBaseline='top';
  // Measuring the whole code takes long, so never on a mere change of color.
  var fit=[w,pen.font,holo.fonts].join();
  if(!this.lines||this.fit!==fit){this.lines=this.read(pen,w);this.fit=fit;}
  pen.beginPath();pen.rect(x,y,w,h);pen.clip();
  // The clock decides the place, so a rebuilt window goes on where it was.
  var way=Date.now()/1000%1e8*this.speed/this.step,first=Math.floor(way),part=way-first;
  if(holo.calm) part=1;
  var rows=Math.floor(h/this.step),total=this.lines.length;
  for(var i=0;i<=rows;i++){
    var line=this.lines[(first+i)%total],at=h-(rows-i+part)*this.step,text=line.text;
    if(!text) continue;
    // The newest line is still being typed. Old ones dissolve at the top.
    var isTyped=i===rows,alpha=Math.max(0,Math.min(1,(at+4)/(h*.3)));
    if(isTyped) text=text.slice(0,Math.ceil(text.length*Math.min(1,part*1.25)));
    var isHot=isTyped||line.kind==='hot';
    pen.fillStyle=shade(isHot?c.white:c.text,alpha*(isHot?1:line.kind==='note'?.55:.8));
    pen.shadowColor=shade(c.accent,1);pen.shadowBlur=isHot?8:0;
    pen.fillText(text,x+line.inset,y+at);
    if(isTyped) pen.fillRect(x+line.inset+pen.measureText(text).width+3,y+at,5,this.size);
  }
  pen.restore();
};
// End of the hologram code.
