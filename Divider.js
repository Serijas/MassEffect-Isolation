// The dividers between the panels: a strip at the edge of the panel and the chat.
//   <div class="divider" data-divider="side"></div>
// "side" moves the line between the map and the right side, "level" the one
// between panel and chat. Divider.dm moves the panels.
var divider={strip:null,timer:0},dividerParts={side:50,level:50};
function setDividers(side,level){
  dividerParts={side:parseFloat(side),level:parseFloat(level)};
}
function sendDivider(ends){
  clearTimeout(divider.timer);divider.timer=0;
  var part=divider.part+(divider.now-divider.from)/divider.whole*100;
  part=Math.round(Math.max(12,Math.min(88,part))*10)/10;
  if(part===divider.sent&&!ends) return;
  location.href='byond://?src=__CLIENT_REF__;divider='+divider.name+';part='+part+(divider.sent===undefined?';begins=1':'')+(ends?';ends=1':'');
  divider.sent=part;
  dividerParts[divider.name]=part;
}
document.querySelectorAll('.divider').forEach(function(strip){
  var name=strip.dataset.divider;
  function place(event){return name==='level'?event.screenY:event.screenX;}
  strip.addEventListener('pointerdown',function(event){
    if(event.button) return;
    strip.setPointerCapture(event.pointerId);
    strip.classList.add('held');
    var part=dividerParts[name];
    // Both strips belong to a page behind its divider, to the right or below.
    divider={strip:strip,timer:0,name:name,part:part,from:place(event),now:place(event),whole:(name==='level'?innerHeight:innerWidth)*100/(100-part)};
  });
  strip.addEventListener('pointermove',function(event){
    if(divider.strip!==strip) return;
    divider.now=place(event);
    // Not on every movement: a new link would cancel the last one.
    if(!divider.timer) divider.timer=setTimeout(sendDivider,50);
  });
  function letGo(){
    if(divider.strip!==strip) return;
    strip.classList.remove('held');
    divider.strip=null;
    clearTimeout(divider.timer);
    // A moment later, so it does not cancel the last movement either.
    if(divider.now!==divider.from) setTimeout(function(){sendDivider(true);},60);
    setTimeout(focusMap,250);
  }
  strip.addEventListener('pointerup',letGo);
  strip.addEventListener('pointercancel',letGo);
  // No text gets selected, and Theme.js does not take over the keyboard yet.
  strip.addEventListener('mousedown',function(event){event.preventDefault();});
  strip.addEventListener('mouseup',function(event){event.stopPropagation();});
});