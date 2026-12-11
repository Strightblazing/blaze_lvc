/*
---------------------------------------------------
LUXART VEHICLE CONTROL V3 (FOR FIVEM)
---------------------------------------------------
Made by TrevorBarns
---------------------------------------------------
This program is free software: you can redistribute it and/or modify
it under the terms of the GNU General Public License as published by
the Free Software Foundation, either version 3 of the License, or
(at your option) any later version.

This program is distributed in the hope that it will be useful,
but WITHOUT ANY WARRANTY; without even the implied warranty of
MERCHANTABILITY or FITNESS FOR A PARTICULAR PURPOSE.  See the
GNU General Public License for more details.

You should have received a copy of the GNU General Public License
along with this program.  If not, see <https://www.gnu.org/licenses/>.
---------------------------------------------------
*/

var time_folder = "day/";
var ta_pattern = "ta/pattern_3/";
var audioPlayer = null;
var soundID = 0;
var scale = 0.6;
var pos1 = 0, pos2 = 0, pos3 = 0, pos4 = 0;

const elements = 
{
	sirenbox: 	document.getElementById("sirenbox"),
	lswitch: 	document.getElementById("slide"),
	siren: 		document.getElementById("siren"),
	horn: 		document.getElementById("horn"),
	tkd: 		document.getElementById("tkd"),
	lock: 		document.getElementById("lock"),
	ta: 		document.getElementById("ta"),
}

const backup = 
{ 
	left: elements.sirenbox.style.left, 
	top: elements.sirenbox.style.top,
}


// Blaze LVC: light buttons (Config.Lights). buttons = [{ key, label, color, on }] or false to hide.
//	In HUD move mode the bar shows (a sample if you are not in such a vehicle): drag it to move it,
//	mouse wheel over it to resize it. The siren box resizes with the mouse wheel too.
const LIGHT_COLORS = { green: 1, blue: 1, red: 1, amber: 1 };
const LIGHT_SAMPLE = [
	{ key: 1, keyLabel: "NUM 1", label: "Stage 1", color: "amber", on: true },
	{ key: 2, keyLabel: "NUM 2", label: "Stage 2", color: "blue", on: false },
	{ key: 3, keyLabel: "NUM 3", label: "Stage 3", color: "red", on: false },
];
var lightBox = document.getElementById("lightbox");
var lightButtons = false;
var light = { moved: false, left: 0, top: 0, scale: 1 };
var lightStart = null;
var sirenScaleStart = null;

function applyLight() {
	if ( light.moved ) {
		lightBox.style.left = light.left + "px";
		lightBox.style.top = light.top + "px";
		lightBox.style.bottom = "auto";
		lightBox.style.transformOrigin = "left top";
		lightBox.style.transform = "scale(" + light.scale + ")";
	} else {
		lightBox.style.left = "50%";
		lightBox.style.top = "auto";
		lightBox.style.bottom = "1.2%";
		lightBox.style.transformOrigin = "center bottom";
		lightBox.style.transform = "translateX(-50%) scale(" + light.scale + ")";
	}
}

function setLightButtons(buttons) {
	lightButtons = buttons;
	renderLights();
}

function renderLights() {
	var buttons = lightButtons;
	if ( (!buttons || !buttons.length) && moveStart != null ) {
		buttons = LIGHT_SAMPLE;
	}
	var box = lightBox;
	box.textContent = "";
	if (!buttons || !buttons.length) {
		box.style.display = "none";
		return;
	}
	buttons.forEach(function(b) {
		var el = document.createElement("div");
		var color = LIGHT_COLORS[b.color] ? b.color : "green";
		el.className = "lightbtn " + color + (b.on ? " on" : "");
		el.textContent = b.label;
		var key = document.createElement("span");
		key.className = "key";
		key.textContent = (b.keyLabel != null) ? b.keyLabel : ("NUM " + b.key);
		if ( key.textContent == "" ) { key.style.display = "none"; }
		el.appendChild(key);
		box.appendChild(el);
	});
	box.style.display = "flex";
}

window.addEventListener('message', function(event) {
	var type = event.data._type;
	if (type == "audio") {
		playSound(event.data.file, event.data.volume);
	}else if ( type == "lights:set" ) {
		setLightButtons(event.data.buttons);
	}else if ( type == "lights:setHud" ) {
		var d = event.data.hud || {};
		light.moved = d.moved === true;
		light.left = Number(d.left) || 0;
		light.top = Number(d.top) || 0;
		light.scale = Math.min(2.5, Math.max(0.4, Number(d.scale) || 1));
		applyLight();
	}else if ( type == "setResourceName" ) {
		resourceName = event.data.name
	}else if (type == "hud:setItemState") {

		var item = event.data.item;
		var state = event.data.state;
		
		switch ( item ){
			case "hud":
				if ( state == true ) {
					elements.sirenbox.style.display = "inline";
				}else{
					elements.sirenbox.style.display = "none";
				}
				break;
			case "switch":
				if ( state == true ) {
					elements.lswitch.src= "../textures/"+ time_folder + "slide_on.png";
				}else{
					elements.lswitch.src= "../textures/"+ time_folder + "slide_off.png";					
				}
				break;
			case "siren":
				if ( state == true ) {
					elements.siren.src= "../textures/" + time_folder + "siren_on.png";
				}else{
					elements.siren.src= "../textures/" + time_folder + "siren_off.png";		
				}			
				break;
			case "horn":
				if ( state == true ) {
					elements.horn.src= "../textures/" + time_folder + "horn_on.png";					
				}else{
					elements.horn.src= "../textures/" + time_folder + "horn_off.png";
				}				
				break;
			case "tkd":
				if ( state == true ) {
					elements.tkd.src= "../textures/" + time_folder + "tkd_on.png";					
				}else{
					elements.tkd.src= "../textures/" + time_folder + "tkd_off.png";
				}			
				break;			
			case "lock":
				if ( state == true ) {
					elements.lock.src= "../textures/" + time_folder + "lock_on.png";					
				}else{
					elements.lock.src= "../textures/" + time_folder + "lock_off.png";
				}				
				break;
			case "ta":
				if ( state == 1 ) {
					elements.ta.src = "../textures/" + ta_pattern + "ta_left.gif";
				}else if ( state == 2 ){
					elements.ta.src = "../textures/" + ta_pattern + "ta_right.gif";
				}else if ( state == 3 ){
					elements.ta.src = "../textures/" + ta_pattern + "ta_center.gif";
				}else if ( state == 0 ){
					elements.ta.src = "../textures/" + time_folder + "ta_off.gif";
				}
				break;			
			case "ta_pattern":
					ta_pattern = "ta/pattern_" + state + "/"
					break;
			case "time":
					time_folder = state + "/"
					break;
			default:
				break;
		}
	}else if ( type == "hud:setHudScale" ){
		scale = event.data.scale
		elements.sirenbox.style.transform = "scale(" + scale + " )";
	}else if ( type == "hud:getHudScale" ){
		sendData( "hud:sendHudScale", scale = scale );
	}else if ( type == "hud:setHudPosition" ){
		try{
			elements.sirenbox.style.left = event.data.pos.left;
			elements.sirenbox.style.top = event.data.pos.top;
		}catch(error)
		{}
	}else if ( type == "hud:moveStart" ){
		moveStart = { left: elements.sirenbox.style.left, top: elements.sirenbox.style.top };
		lightStart = Object.assign({}, light);
		sirenScaleStart = scale;
		keysDown = {};
		renderLights();
	}else if ( type == "hud:resetPosition" ){
		elements.sirenbox.style.left = backup.left;
		elements.sirenbox.style.top = backup.top;
		light.moved = false;
		applyLight();
		sendData( "lights:saveHud", light );
	}
});


// Exit HUD Move Mode: Backspace / Enter / right-click save the new position, Esc puts it back
var moveStart = null;
// Only keys pressed down during move mode count. The Enter that picked "Move Mode" in the menu is released
// after move mode starts, and must not end it straight away.
var keysDown = {};

function saveMove() {
	sendData( "hud:setHudPositon", { left: elements.sirenbox.style.left, top: elements.sirenbox.style.top, scale: scale } );
	sendData( "lights:saveHud", light );
	sendData( "hud:setMoveState", { state: false, saved: true } );
	moveStart = null;
	renderLights();
}

function cancelMove() {
	if ( moveStart != null ) {
		elements.sirenbox.style.left = moveStart.left;
		elements.sirenbox.style.top = moveStart.top;
		if ( sirenScaleStart != null ) {
			scale = sirenScaleStart;
			elements.sirenbox.style.transform = "scale(" + scale + " )";
		}
		if ( lightStart != null ) {
			light = lightStart;
			applyLight();
		}
	}
	sendData( "hud:setMoveState", { state: false, saved: false } );
	moveStart = null;
	renderLights();
}

// Mouse wheel in move mode: resize the box under the mouse
document.addEventListener( "wheel", function( event ) {
	if ( moveStart == null ) {
		return;
	}
	var step = event.deltaY < 0 ? 0.05 : -0.05;
	if ( lightBox.contains( event.target ) ) {
		light.scale = Math.round( Math.min( 2.5, Math.max( 0.4, light.scale + step ) ) * 100 ) / 100;
		applyLight();
	} else if ( elements.sirenbox.contains( event.target ) ) {
		scale = Math.round( Math.min( 2.0, Math.max( 0.2, scale + step ) ) * 100 ) / 100;
		elements.sirenbox.style.transform = "scale(" + scale + " )";
	}
} );

// Drag the light bar in move mode
lightBox.onmousedown = function( e ) {
	if ( moveStart == null ) {
		return;
	}
	e.preventDefault();
	var rect = lightBox.getBoundingClientRect();
	light.moved = true;
	light.left = rect.left;
	light.top = rect.top;
	applyLight();
	var startX = e.clientX, startY = e.clientY, baseLeft = light.left, baseTop = light.top;
	document.onmousemove = function( ev ) {
		light.left = baseLeft + ev.clientX - startX;
		light.top = baseTop + ev.clientY - startY;
		applyLight();
	};
	document.onmouseup = function() {
		document.onmousemove = null;
		document.onmouseup = null;
	};
};

$( document ).keydown( function( event ) {
	if ( moveStart != null ) {
		keysDown[event.keyCode] = true;
	}
} );

$( document ).keyup( function( event ) {
	if ( moveStart == null || !keysDown[event.keyCode] ) {
		return;
	}
	keysDown[event.keyCode] = false;
	//					Backspace				Enter
	if ( event.keyCode == 8 || event.keyCode == 13 ) {
		saveMove();
	//						Esc
	} else if ( event.keyCode == 27 ) {
		cancelMove();
	}
} );

$( document ).contextmenu( function( event ) {
	event.preventDefault();
	if ( moveStart == null ) {
		return;
	}
	saveMove();
} );


// This function is used to send data back through to the LUA side 
function sendData( name, data ) {
	$.post( "https://" + GetParentResourceName() + "/" + name, JSON.stringify( data ), function( datab ) {
		if ( datab != "ok" ) {
			console.log( datab );
		}            
	} );
}


//Credit to xotikorukx playSound Fn.
function playSound(file, volume){
  if (audioPlayer != null) {
	audioPlayer.pause();
  }

  soundID++;

  audioPlayer = new Audio("../sounds/" + file + ".ogg");
  audioPlayer.volume = volume;
  var didPlayPromise = audioPlayer.play();

  if (didPlayPromise === undefined) {
	audioPlayer = null; //The audio player crashed. Reset it so it doesn't crash the next sound.
  } else {
	didPlayPromise.then(_ => { //This does not execute until the audio is playing.
	}).catch(error => {
	  audioPlayer = null; //The audio player crashed. Reset it so it doesn't crash the next sound.
	})
  }
}
  
  
// Drag to move functions below.
elements.sirenbox.onmousedown = dragMouseDown;

function dragMouseDown(e) {
  e = e || window.event;
  e.preventDefault();
  // get the mouse cursor position at startup:
  pos3 = e.clientX;
  pos4 = e.clientY;
  document.onmouseup = closeDragElement;
  // call a function whenever the cursor moves:
  document.onmousemove = elementDrag;
}

function elementDrag(e) {
  e = e || window.event;
  e.preventDefault();
  // calculate the new cursor position:
  pos1 = pos3 - e.clientX;
  pos2 = pos4 - e.clientY;
  pos3 = e.clientX;
  pos4 = e.clientY;
  // set the element's new position:
  elements.sirenbox.style.top = (elements.sirenbox.offsetTop - pos2) + "px";
  elements.sirenbox.style.left = (elements.sirenbox.offsetLeft - pos1) + "px";
}

function closeDragElement() {
  // stop moving when mouse button is released:
  document.onmouseup = null;
  document.onmousemove = null;
}
