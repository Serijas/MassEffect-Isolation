// The mouse pointer of the windows, in the pointer color of the player's style. Theme.css
// says where each one is used. Pointer.dm does the same for the map.
//
// A browser only shows a pointer picture that fits completely into its page. The pages of
// the main window go on behind their panel's right and bottom edge, so the pointer stays
// whole there (see WidePage() in Pointer.dm). For the other edges every pointer is a list,
// and the browser takes the first one that fits: the arrow is cut off where the page ends,
// and the text line and the divider arrows slide.
//
// One color needs more than 300 pictures. So they are made for one color at a time, and
// never for a color that has already changed again: while a player drags in the color
// picker, drawPointers(300) recolors only the preview pictures and makes the lists once
// the color has rested for that many milliseconds.
var pointerWork={wanted:'',made:'',isBusy:false,timer:0,links:[],sources:{}};
function drawPointers(rest){
  var hex=getComputedStyle(document.documentElement).getPropertyValue('--pointer').trim().toLowerCase();
  if(hex===pointerWork.wanted) return;
  pointerWork.wanted=hex;
  clearTimeout(pointerWork.timer);pointerWork.timer=0;
  if(!rest){makePointers();return;}
  showPointers(hex);
  pointerWork.timer=setTimeout(function(){pointerWork.timer=0;makePointers();},rest);
}
// Tiny pictures that are read back at once: much faster without the graphics card.
var plainPen={willReadFrequently:true};
// The dots of a picture, read only once.
function pointerSource(name){
  if(!pointerWork.sources[name]) pointerWork.sources[name]=new Promise(function(done){
    var picture=new Image();
    picture.onload=function(){
      var canvas=document.createElement('canvas'),pen=canvas.getContext('2d',plainPen);
      canvas.width=picture.width;canvas.height=picture.height;
      pen.drawImage(picture,0,0);
      done(pen.getImageData(0,0,canvas.width,canvas.height));
    };
    picture.src='data:image/png;base64,'+pointerPictures[name][0];
  });
  return pointerWork.sources[name];
}
function colorPointer(name,hex){
  var color=[1,3,5].map(function(i){return parseInt(hex.substr(i,2),16);});
  function mix(goal,amount){return color.map(function(v){return v+(goal-v)*amount;});}
  // The color itself, its bright edge and its dark rim, as in Pointer.dm.
  var parts=[color,mix(255,.84),mix(0,.84)];
  return pointerSource(name).then(function(source){
    var canvas=document.createElement('canvas');
    canvas.width=source.width;canvas.height=source.height;
    var pixels=new ImageData(new Uint8ClampedArray(source.data),source.width,source.height),dots=pixels.data;
    // Red, green and blue say how much of each color a pixel gets.
    for(var i=0;i<dots.length;i+=4){
      var share=[dots[i],dots[i+1],dots[i+2]];
      for(var k=0;k<3;k++) dots[i+k]=(share[0]*parts[0][k]+share[1]*parts[1][k]+share[2]*parts[2][k])/255;
    }
    canvas.getContext('2d',plainPen).putImageData(pixels,0,0);
    canvas.dots=dots;
    return canvas;
  });
}
// Only the pictures in the preview of the Interface Style window.
function showPointers(hex){
  if(pointerWork.isShowing) return;
  pointerWork.isShowing=true;
  requestAnimationFrame(function(){pointerWork.isShowing=false;recolorPreview(pointerWork.wanted);});
}
function recolorPreview(hex){
  ['arrow','over','text','wide'].forEach(function(name){
    colorPointer(name,hex).then(function(picture){
      if(hex===pointerWork.wanted) document.documentElement.style.setProperty('--picture_'+name,'url('+picture.toDataURL()+')');
    });
  });
}
function makePointers(){
  // The run that is still busy starts the next one itself.
  if(pointerWork.isBusy||pointerWork.made===pointerWork.wanted) return;
  pointerWork.isBusy=true;
  var hex=pointerWork.wanted,values={},links=[];
  // A short link to a picture, for a list like: url(...) 6 5,url(...) 2 9,default
  // It is loaded before it is used, or the Windows pointer would show for a moment.
  function link(canvas){
    return new Promise(function(done,fail){
      canvas.toBlob(function(blob){
        if(!blob){fail();return;}
        var url=URL.createObjectURL(blob),picture=new Image();
        links.push({url:url,picture:picture});
        picture.onload=picture.onerror=function(){done('url('+url+')');};
        picture.src=url;
      });
    });
  }
  function finish(name,list,spare){
    spare.forEach(function(last){values['--pointer_'+name+(last==='none'?'_held':'')]=list.join(',')+','+last;});
  }
  function cutting(name,spare){
    var from=pointerPictures[name];
    return colorPointer(name,hex).then(function(picture){
      values['--picture_'+name]='url('+picture.toDataURL()+')';
      var whole=trimmed(picture,4),x=from[1]-whole.x,y=from[2]-whole.y;
      var across=cuts(x,whole.canvas.width-x),down=cuts(y,whole.canvas.height-y),all=[];
      across.forEach(function(h){down.forEach(function(v){
        // To the pixel along an edge, in steps in a corner: every pair would be too many.
        if(h.isWhole||v.isWhole||h.isStep&&v.isStep) all.push({x:h.before,y:v.before,w:h.before+h.after,h:v.before+v.after});
      });});
      // The one that shows the most comes first.
      all.sort(function(a,b){return b.w*b.h-a.w*a.h;});
      return Promise.all(all.map(function(one){
        var canvas=document.createElement('canvas');
        canvas.width=one.w;canvas.height=one.h;
        canvas.getContext('2d',plainPen).drawImage(whole.canvas,one.x-x,one.y-y);
        return link(canvas);
      })).then(function(urls){
        finish(name,urls.map(function(url,i){return url+' '+all[i].x+' '+all[i].y;}),[spare]);
      });
    });
  }
  // How much of the picture can show in one direction: before the tip, and from the tip on.
  function cuts(before,after){
    var all=[{before:before,after:after,isWhole:true}];
    for(var i=0;i<before;i++) all.push({before:i,after:after,isStep:i%3===0});
    for(i=1;i<after;i++) all.push({before:before,after:i,isStep:i%3===1});
    return all;
  }
  function sliding(name,spare){
    var from=pointerPictures[name];
    return colorPointer(name,hex).then(function(picture){
      values['--picture_'+name]='url('+picture.toDataURL()+')';
      var cut=trimmed(picture,4),spots=[];
      places(from[1]-cut.x,cut.canvas.width).forEach(function(x){
        places(from[2]-cut.y,cut.canvas.height).forEach(function(y){spots.push([x[0],y[0],x[1]+y[1]]);});
      });
      // The one closest to the middle that fits.
      spots.sort(function(a,b){return a[2]-b[2];});
      return link(cut.canvas).then(function(url){
        finish(name,spots.map(function(spot){return url+' '+spot[0]+' '+spot[1];}),spare);
      });
    });
  }
  function trimmed(picture,faint){
    var w=picture.width,left=w,right=0,top=w,bottom=0;
    for(var i=0;i<w*w;i++) if(picture.dots[i*4+3]>faint){
      left=Math.min(left,i%w);right=Math.max(right,i%w);top=Math.min(top,i/w|0);bottom=Math.max(bottom,i/w|0);
    }
    var canvas=document.createElement('canvas');
    canvas.width=right-left+1;canvas.height=bottom-top+1;
    canvas.getContext('2d',plainPen).drawImage(picture,-left,-top);
    return {canvas:canvas,x:left,y:top};
  }
  // Where the mouse can be on a picture of this size, and how far that is from the middle.
  function places(center,size){
    var all=[0,size-1];
    for(var at=center%2;at<size-1;at+=2) if(at) all.push(at);
    return all.map(function(v){return [v,Math.abs(v-center)];});
  }
  // While a divider is held the mouse can be ahead of its page. No page can show a pointer
  // there, so the glowing line alone has to do (none) until it has caught up.
  Promise.all([cutting('arrow','default'),cutting('over','pointer'),sliding('text',['text']),
    sliding('wide',['ew-resize','none']),sliding('tall',['ns-resize','none'])]).then(function(){
    var root=document.documentElement.style,old=pointerWork.links;
    // All at once, so the page is only worked through a single time.
    for(var key in values) root.setProperty(key,values[key]);
    pointerWork.links=links;pointerWork.made=hex;pointerWork.isBusy=false;
    old.forEach(function(one){URL.revokeObjectURL(one.url);});
    // Another color was chosen in the meantime, and nobody waits for it to rest.
    if(!pointerWork.timer) makePointers();
  }).catch(function(){pointerWork.isBusy=false;});
}
drawPointers();
