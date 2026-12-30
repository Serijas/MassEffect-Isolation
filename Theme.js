function setTheme(json){
  var theme=JSON.parse(json);
  for(var key in theme) document.documentElement.style.setProperty('--'+key,theme[key]);
  drawPointers();
}
__POINTER_JS__
function focusMap(){location.href='byond://winset?command=.focus-game';}
function ready(page){
  window.addEventListener('load',function(){
    setTimeout(function(){location.href='byond://?src=__CLIENT_REF__;window_ready='+page;},50);
  });
}
// Give the keyboard back to the game, but keep it while text is selected.
document.addEventListener('mouseup',function(event){
  if(window.keepsKeyboard) return;
  if(!event.target.closest('button,a')&&!String(getSelection())) focusMap();
});
document.addEventListener('keydown',function(event){
  if(window.keepsKeyboard) return;
  // Space is for running. It must not press the button that was clicked last.
  if(event.key===' ') event.preventDefault();
  // The radial menu, see Radial.dm. It takes the keyboard back to the game by itself.
  if(event.key==='Shift'){
    if(!event.repeat&&!event.ctrlKey) location.href='byond://winset?command=.radial-down';
    return;
  }
  if(event.key==='Enter'){
    event.preventDefault();
    location.href='byond://winset?command=.begin-chat';
  }
  else if(!event.ctrlKey&&!event.altKey) focusMap();
});
document.addEventListener('keyup',function(event){
  if(!window.keepsKeyboard&&event.key==='Shift') location.href='byond://winset?command=.radial-up';
});
// The radial menu can be held open with Shift, and then a click would mark text.
document.addEventListener('mousedown',function(event){
  if(!window.keepsKeyboard&&event.shiftKey) event.preventDefault();
});
// The character creator is open: the next click beside it closes it.
var creatorIsOpen=false;
function setCreatorOpen(value){creatorIsOpen=value==='1';}
document.addEventListener('mousedown',function(){
  if(!creatorIsOpen) return;
  creatorIsOpen=false;
  location.href='byond://?src=__CLIENT_REF__;creator=leave';
});
