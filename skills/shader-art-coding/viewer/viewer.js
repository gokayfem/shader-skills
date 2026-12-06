const element = id => document.getElementById(id);
const canvas = element('view');
const gl = canvas.getContext('webgl2', {antialias:false, preserveDrawingBuffer:true});
const title = name => name.split('-').map(word=>word[0].toUpperCase()+word.slice(1)).join(' ');
const menu = element('scene'), modes = element('mode'), pathSelect = element('path');
for (const name of Object.keys(DATA.scenes).sort()) menu.add(new Option(title(name),name));
menu.value = Object.hasOwn(DATA.scenes,location.hash.slice(1)) ? location.hash.slice(1) : 'lensed-disk';
let image, buffer, targets=[], frame=0, time=0, playing=true, previous=0, nextFrame=0;
let mouse=[0,0,0,0], scene, vs;
let temporalPasses=null, temporalTargets=null, customInstance=null;
let baseSeed=1337, historyReset=true, lastDt=1/60, lastCut=true;
let currentState=null, prevState=null;
const adaptiveWidths=[320,480,640,800,960,1280];
let cadence=[], fastWindows=0, recoveryWindows=2;
function resetCadence() {
    cadence=[]; fastWindows=0; recoveryWindows=2;
}

const DEFAULT_RIG={
    heroRo:[0,0.85,3.8], heroTa:[0,0.42,0], fov:45, roll:0,
    strafeAmp:[1.35,0.06,0.18], strafeFreq:1.15,
    disoccludeStart:[-1.05,0.82,3.4], disoccludeEnd:[1.05,0.82,3.0], disoccludePeriod:2.0,
    cutB:{ro:[2.2,1.45,-1.6], ta:[0,0.45,0], fov:50, roll:0}, cutPeriod:0.5,
    near:0.05, far:400.0
};
const PATH_IDS={still:0, strafe:1, 'wind-only':2, disocclusion:3, cut:4};

const sub3=(a,b)=>[a[0]-b[0],a[1]-b[1],a[2]-b[2]];
const dot3=(a,b)=>a[0]*b[0]+a[1]*b[1]+a[2]*b[2];
const cross3=(a,b)=>[a[1]*b[2]-a[2]*b[1],a[2]*b[0]-a[0]*b[2],a[0]*b[1]-a[1]*b[0]];
const norm3=v=>{const l=Math.hypot(v[0],v[1],v[2])||1;return [v[0]/l,v[1]/l,v[2]/l];};
const lerp3=(a,b,t)=>[a[0]+(b[0]-a[0])*t,a[1]+(b[1]-a[1])*t,a[2]+(b[2]-a[2])*t];
function mat4Mul(a,b) {
    const out=new Float32Array(16);
    for(let c=0;c<4;c++) for(let r=0;r<4;r++) {
        out[c*4+r]=a[r]*b[c*4]+a[4+r]*b[c*4+1]+a[8+r]*b[c*4+2]+a[12+r]*b[c*4+3];
    }
    return out;
}
function mat4Invert(m) {
    const inv=new Float32Array(16);
    inv[0]=m[5]*m[10]*m[15]-m[5]*m[11]*m[14]-m[9]*m[6]*m[15]+m[9]*m[7]*m[14]+m[13]*m[6]*m[11]-m[13]*m[7]*m[10];
    inv[4]=-m[4]*m[10]*m[15]+m[4]*m[11]*m[14]+m[8]*m[6]*m[15]-m[8]*m[7]*m[14]-m[12]*m[6]*m[11]+m[12]*m[7]*m[10];
    inv[8]=m[4]*m[9]*m[15]-m[4]*m[11]*m[13]-m[8]*m[5]*m[15]+m[8]*m[7]*m[13]+m[12]*m[5]*m[11]-m[12]*m[7]*m[9];
    inv[12]=-m[4]*m[9]*m[14]+m[4]*m[10]*m[13]+m[8]*m[5]*m[14]-m[8]*m[6]*m[13]-m[12]*m[5]*m[10]+m[12]*m[6]*m[9];
    inv[1]=-m[1]*m[10]*m[15]+m[1]*m[11]*m[14]+m[9]*m[2]*m[15]-m[9]*m[3]*m[14]-m[13]*m[2]*m[11]+m[13]*m[3]*m[10];
    inv[5]=m[0]*m[10]*m[15]-m[0]*m[11]*m[14]-m[8]*m[2]*m[15]+m[8]*m[3]*m[14]+m[12]*m[2]*m[11]-m[12]*m[3]*m[10];
    inv[9]=-m[0]*m[9]*m[15]+m[0]*m[11]*m[13]+m[8]*m[1]*m[15]-m[8]*m[3]*m[13]-m[12]*m[1]*m[11]+m[12]*m[3]*m[9];
    inv[13]=m[0]*m[9]*m[14]-m[0]*m[10]*m[13]-m[8]*m[1]*m[14]+m[8]*m[2]*m[13]+m[12]*m[1]*m[10]-m[12]*m[2]*m[9];
    inv[2]=m[1]*m[6]*m[15]-m[1]*m[7]*m[14]-m[5]*m[2]*m[15]+m[5]*m[3]*m[14]+m[13]*m[2]*m[7]-m[13]*m[3]*m[6];
    inv[6]=-m[0]*m[6]*m[15]+m[0]*m[7]*m[14]+m[4]*m[2]*m[15]-m[4]*m[3]*m[14]-m[12]*m[2]*m[7]+m[12]*m[3]*m[6];
    inv[10]=m[0]*m[5]*m[15]-m[0]*m[7]*m[13]-m[4]*m[1]*m[15]+m[4]*m[3]*m[13]+m[12]*m[1]*m[7]-m[12]*m[3]*m[5];
    inv[14]=-m[0]*m[5]*m[14]+m[0]*m[6]*m[13]+m[4]*m[1]*m[14]-m[4]*m[2]*m[13]-m[12]*m[1]*m[6]+m[12]*m[2]*m[5];
    inv[3]=-m[1]*m[6]*m[11]+m[1]*m[7]*m[10]+m[5]*m[2]*m[11]-m[5]*m[3]*m[10]-m[9]*m[2]*m[7]+m[9]*m[3]*m[6];
    inv[7]=m[0]*m[6]*m[11]-m[0]*m[7]*m[10]-m[4]*m[2]*m[11]+m[4]*m[3]*m[10]+m[8]*m[2]*m[7]-m[8]*m[3]*m[6];
    inv[11]=-m[0]*m[5]*m[11]+m[0]*m[7]*m[9]+m[4]*m[1]*m[11]-m[4]*m[3]*m[9]-m[8]*m[1]*m[7]+m[8]*m[3]*m[5];
    inv[15]=m[0]*m[5]*m[10]-m[0]*m[6]*m[9]-m[4]*m[1]*m[10]+m[4]*m[2]*m[9]+m[8]*m[1]*m[6]-m[8]*m[2]*m[5];
    let det=m[0]*inv[0]+m[1]*inv[4]+m[2]*inv[8]+m[3]*inv[12];
    if(Math.abs(det)<1e-12) return inv;
    det=1/det;
    for(let i=0;i<16;i++) inv[i]*=det;
    return inv;
}
function buildCameraPose(ro, ta, roll, fov, aspect, near, far) {
    const w=norm3(sub3(ta,ro));
    const up=[Math.sin(roll),Math.cos(roll),0];
    const u=norm3(cross3(w,up));
    const v=cross3(u,w);
    const cam=new Float32Array([u[0],u[1],u[2], v[0],v[1],v[2], w[0],w[1],w[2]]);
    const focal=1/Math.tan((fov*Math.PI)/360);
    const view=new Float32Array([
        u[0],v[0],-w[0],0,
        u[1],v[1],-w[1],0,
        u[2],v[2],-w[2],0,
        -dot3(u,ro),-dot3(v,ro),dot3(w,ro),1
    ]);
    const nf=1/(near-far);
    const proj=new Float32Array([
        focal/aspect,0,0,0,
        0,focal,0,0,
        0,0,(far+near)*nf,-1,
        0,0,2*far*near*nf,0
    ]);
    const viewProj=mat4Mul(proj,view);
    const invViewProj=mat4Invert(viewProj);
    return {ro:[...ro],ta:[...ta],roll,fov,focal,near,far,cam,view,proj,viewProj,invViewProj};
}
function evaluateCameraPath(pathName, rig, t, aspect) {
    const r={...DEFAULT_RIG,...(rig||{})};
    let ro=r.heroRo, ta=r.heroTa, fov=r.fov, roll=r.roll, windActive=0, animTime=0, shotId=0;
    if(pathName==='strafe') {
        const phase=t*(r.strafeFreq??1.15), s=Math.sin(phase), c=Math.cos(phase), amp=r.strafeAmp;
        ro=[r.heroRo[0]+amp[0]*s, r.heroRo[1]+amp[1]*Math.sin(2*phase), r.heroRo[2]+amp[2]*(1-c)];
        ta=[r.heroTa[0]+0.15*amp[0]*s, r.heroTa[1], r.heroTa[2]];
    } else if(pathName==='wind-only') {
        windActive=1; animTime=t;
    } else if(pathName==='disocclusion') {
        const u=0.5-0.5*Math.cos((2*Math.PI*t)/Math.max(r.disoccludePeriod||2.0,1e-4));
        ro=lerp3(r.disoccludeStart,r.disoccludeEnd,u);
        if(r.disoccludeTaStart && r.disoccludeTaEnd) ta=lerp3(r.disoccludeTaStart,r.disoccludeTaEnd,u);
    } else if(pathName==='cut') {
        const period=Math.max(r.cutPeriod||0.5,1e-4);
        shotId=Math.floor((t+1e-6)/period)%2;
        if(shotId===1 && r.cutB) {
            ro=r.cutB.ro; ta=r.cutB.ta; fov=r.cutB.fov??r.fov; roll=r.cutB.roll??r.roll;
        }
        windActive=1; animTime=t;
    }
    return {camera:buildCameraPose(ro,ta,roll,fov,aspect,r.near,r.far),windActive,animTime,shotId};
}
const currentPath=()=>pathSelect?.value||'still';
const frameSeedFor=idx=>(baseSeed^Math.imul((idx|0)+1,0x9E3779B9))>>>0;
function updateFrameState(dt, forceCut=false) {
    const aspect=canvas.width/Math.max(canvas.height,1);
    const evalState=evaluateCameraPath(currentPath(),scene?.cameraRig,time,aspect);
    const cut=Boolean(forceCut || historyReset || frame===0 || !prevState || evalState.shotId!==prevState.shotId);
    const prev=prevState && !cut ? prevState : evalState;
    lastDt=dt; lastCut=cut; historyReset=false;
    currentState={
        width:canvas.width, height:canvas.height, frame, time, dt,
        seed:baseSeed, frameSeed:frameSeedFor(frame), path:currentPath(),
        windActive:evalState.windActive, animTime:evalState.animTime, prevAnimTime:prev.animTime,
        cut, shotId:evalState.shotId, mode:Number(modes.value||0), parameters:{...parameters},
        camera:evalState.camera, prevCamera:prev.camera
    };
    prevState=evalState;
    return currentState;
}

function allocTemporalTargets(w,h) {
    for(const t of targets){gl.deleteTexture(t.tex);gl.deleteFramebuffer(t.fb);}
    targets=[]; temporalTargets=null;
    const pair=()=>[target(w,h,true),target(w,h,true)];
    const a=pair(), b=pair(), c=pair();
    targets.push(...a,...b,...c);
    temporalTargets={a,b,c};
    historyReset=true;
}
function resizeOutput(width, height=Math.round(width*9/16)) {
    if (canvas.width===width && canvas.height===height) return;
    canvas.width=width;
    canvas.height=height;
    if (scene?.kind==='transfer' && targets.length) {
        gl.deleteTexture(targets[0].tex);
        gl.deleteFramebuffer(targets[0].fb);
        targets[0]=target(canvas.width,canvas.height,true);
        refreshTransfer();
    } else if (scene?.kind==='temporal' && temporalTargets) {
        allocTemporalTargets(canvas.width,canvas.height);
        resetTemporalHistory();
    } else if (scene?.kind==='custom' && customInstance) {
        customInstance.resize?.(canvas.width,canvas.height);
        historyReset=true;
    }
}
function trackCadence(interval) {
    const mode=element('size').value;
    if (!mode.startsWith('auto') || document.hidden || interval<=0 || interval>=1000) return;
    cadence.push(interval);
    if (cadence.length<45) return;
    const median=cadence.sort((a,b)=>a-b)[22];
    cadence=[];
    const level=adaptiveWidths.indexOf(canvas.width);
    const slow=mode==='auto60'?19:39;
    const fast=mode==='auto60'?17.2:21;
    if (median>slow && level>0) {
        resizeOutput(adaptiveWidths[level-1]);
        fastWindows=0;
        recoveryWindows=Math.min(8,recoveryWindows*2);
    } else if (median<fast && level<adaptiveWidths.length-1) {
        if (++fastWindows>=recoveryWindows) {
            resizeOutput(adaptiveWidths[level+1]);
            fastWindows=0;
        }
    } else {
        fastWindows=0;
    }
    element('scale').value=canvas.width+' × '+canvas.height;
}

// name, label, minimum, maximum, default, increment. Turn just these named constants into live uniforms.
const knobs={
    'patinated-brass':[['SHUFFLE','Stochastic grain',0,1,1,1]],
    'room-radiosity':[['PANEL_X','Lamp position',-0.7,0.7,0.15,0.025],['BOUNCE','Indirect contribution',0,3,1,0.05]],
    'kelp-passage':[['CURRENT','Current strength',0,1.5,0.7,0.05],['SHAFTS','Sun shafts',0,2,0.8,0.05]],
    'sponge-shelf':[['LANTERN','Rim fluorescence',0,3,1.2,0.05]],
    'ribbed-wreck':[['CAMERA_ARC','Orbit angle',0,6.28,0.63,0.02],['DIVE_DEPTH','Dive depth',0,1,0.45,0.02],['MURK','Water attenuation',0.03,0.6,0.16,0.01]],
    'pigment-chamber':[['BOUNCE','Wall bounce',0,3,1,0.05],['PANEL_X','Lamp position',-0.7,0.7,0.15,0.025]],
    'tide-observatory':[['HOUR','Solar hour',0,24,19.7,0.1],['OVERCAST','Cloud cover',0,1,0.32,0.01],['MOON_PHASE','Lunar phase',0,1,0.18,0.01]],
    'woodland-edge':[['CLEARING','Clearing radius',0,3.5,0.7,0.1],['BANK_WIDTH','Wet bank width',0.2,3,1.5,0.1]],
    'cloudline-forest':[['ERROR_PX','Branch error (px)',0.2,8,1.5,0.1],['WIND','Wind strength',0,1.8,0.55,0.05]],
    'lensed-disk':[['INCLINATION','Disk elevation',0.025,0.8,0.17,0.005],['EXPOSURE','Exposure',0.2,3,1.3,0.05]],
    'morpho':[['LAYER_PERIOD_NM','Layer period (nm)',145,184,172,1],['WING_BEAT','Wingbeat rate',0,2,0.62,0.02]],
    'comb-jelly':[['KEY_LIGHT','Side light',0,2,1,0.02],['BEAT_SPEED','Comb beat',0,6,2.6,0.1]],
    'streamline-press':[['RADIUS','Cylinder radius',0.18,0.7,0.37,0.01]],
    'reaction-diffusion':[['FEED','Feed',0.018,0.060,0.035,0.001],['KILL','Removal',0.045,0.070,0.061,0.001]],
    'temporal-slate-reed':[['WIND_STRENGTH','Wind strength',0,2,0.85,0.05],['RIPPLE_AMP','Water ripples',0,1.5,0.22,0.02]]
};
const diagnosticNames={
    'patinated-brass':{2:'Relief normals',5:'Grain / recess / patina'},
    'room-radiosity':{6:'Indirect radiance'},
    'kelp-passage':{3:'Kelp / wildlife / shafts'}, 'sponge-shelf':{2:'Surface normals'},
    'ribbed-wreck':{4:'Trace cost'}, 'pigment-chamber':{6:'Direct / left / right bounce'},
    'tide-observatory':{3:'Clouds / moon / coast'}, 'cloudline-forest':{4:'Branch refinement'},
    'woodland-edge':{3:'Fern / edge shrub / meadow flowers',5:'Root cover / moisture / crown silhouette'},
    'morpho':{3:'Scale return / pigment / veins'},
    'comb-jelly':{3:'Front / rear / thickness'},
    'lensed-disk':{3:'Direct / secondary disk'},
    'streamline-press':{2:'Flow direction and speed'},
    'reaction-diffusion':{3:'Concentrations U and V'},
    'temporal-slate-reed':{1:'Raw (unaccumulated)',2:'Per-feature motion / correspondence',3:'Feature IDs (sky/slate/refl/reed)',4:'Depth & virtual reflection depth',5:'History age',6:'Rejection / disocclusion mask'}
};
let parameters={};
const useTransfer=()=>scene?.kind==='transfer' && element('reuse').checked;
function refreshTransfer(){
    if(useTransfer()) draw(buffer,targets[0],null,0);
}
function displaySource(){
    const src=useTransfer()?scene.cachedImage:scene.image;
    return src.replace(/(#define\s+DEBUG_MODE\s+)\d+/,(_,prefix)=>prefix+modes.value);
}
function controls(){
    parameters={};
    const holder=element('controls');holder.replaceChildren();
    const list=scene?.knobs || knobs[menu.value] || [];
    for(const [name,desc,min,max,initial,step] of list){
        const label=document.createElement('label'), slider=document.createElement('input'), value=document.createElement('output');
        slider.type='range'; Object.assign(slider,{min,max,step,value:initial});
        value.value=String(initial);parameters[name]=initial;
        slider.oninput=()=>{
            parameters[name]=Number(slider.value);value.value=slider.value;
            if(name==="INCLINATION")refreshTransfer();
            if(name==="PANEL_X" && scene.kind==="radiosity")solveRoom();
            if(scene.kind==="temporal"){historyReset=true; if(!playing) advanceTemporal(1,true);}
            if(scene.kind==="custom"){historyReset=true;}
            show();
        };
        label.append(desc,slider,value);holder.append(label);
    }
    holder.hidden=!holder.childElementCount;
}

function compile(type, code) {
    const shader=gl.createShader(type);
    gl.shaderSource(shader,code); gl.compileShader(shader);
    if (!gl.getShaderParameter(shader,gl.COMPILE_STATUS)) {
        const message=gl.getShaderInfoLog(shader); gl.deleteShader(shader); throw Error(message);
    }
    return shader;
}
function link(source,preserveAlpha=false,viewerHost=false) {
    for(const name of Object.keys(parameters)) {
        const declaration=new RegExp('const\\s+float\\s+'+name+'\\s*=\\s*[0-9.]+\\s*;');
        source=source.replace(declaration,'uniform float '+name+';');
    }
    const prelude=viewerHost?DATA.prelude.replace('#version 300 es','#version 300 es\n#define VIEWER_HOST 1'):DATA.prelude;
    const p=gl.createProgram(), fs=compile(gl.FRAGMENT_SHADER,prelude+source+(preserveAlpha?"\nvoid main(){mainImage(st_FragColor,gl_FragCoord.xy);}":DATA.main));
    gl.attachShader(p,vs); gl.attachShader(p,fs); gl.linkProgram(p); gl.deleteShader(fs);
    if (!gl.getProgramParameter(p,gl.LINK_STATUS)) {
        const message=gl.getProgramInfoLog(p); gl.deleteProgram(p); throw Error(message);
    }
    const loc = name=>gl.getUniformLocation(p,name);
    return {
        p, knobs:Object.keys(parameters).map(k=>[k,loc(k)]),
        res:loc('iResolution'), frame:loc('iFrame'), time:loc('iTime'), mouse:loc('iMouse'),
        ch:[loc('iChannel0'),loc('iChannel1'),loc('iChannel2'),loc('iChannel3')],
        uCamPos:loc('uCamPos'), uCamTarget:loc('uCamTarget'), uCamMat:loc('uCamMat'), uCamFocal:loc('uCamFocal'), uViewProj:loc('uViewProj'),
        uPrevCamPos:loc('uPrevCamPos'), uPrevCamTarget:loc('uPrevCamTarget'), uPrevCamMat:loc('uPrevCamMat'), uPrevCamFocal:loc('uPrevCamFocal'), uPrevViewProj:loc('uPrevViewProj'),
        uCut:loc('uCut'), uWindActive:loc('uWindActive'), uAnimTime:loc('uAnimTime'), uPrevAnimTime:loc('uPrevAnimTime'),
        uTimeDelta:loc('uTimeDelta'), uFrameSeed:loc('uFrameSeed'), uPathId:loc('uPathId')
    };
}
function target(w,h,fullPrecision=false) {
    const tex=gl.createTexture(); gl.bindTexture(gl.TEXTURE_2D,tex);
    gl.texStorage2D(gl.TEXTURE_2D,1,fullPrecision?gl.RGBA32F:gl.RGBA16F,w,h);
    for (const k of [gl.TEXTURE_MIN_FILTER,gl.TEXTURE_MAG_FILTER]) gl.texParameteri(gl.TEXTURE_2D,k,fullPrecision?gl.NEAREST:gl.LINEAR);
    for (const k of [gl.TEXTURE_WRAP_S,gl.TEXTURE_WRAP_T]) gl.texParameteri(gl.TEXTURE_2D,k,gl.CLAMP_TO_EDGE);
    const fb=gl.createFramebuffer(); gl.bindFramebuffer(gl.FRAMEBUFFER,fb);
    gl.framebufferTexture2D(gl.FRAMEBUFFER,gl.COLOR_ATTACHMENT0,gl.TEXTURE_2D,tex,0);
    if(gl.checkFramebufferStatus(gl.FRAMEBUFFER)!==gl.FRAMEBUFFER_COMPLETE) throw Error('Floating-point framebuffer unavailable.');
    return {tex,fb,w,h};
}
function bindTemporalUniforms(shader, st) {
    if(!st) return;
    if(shader.uCamPos) gl.uniform3fv(shader.uCamPos, st.camera.ro);
    if(shader.uCamTarget) gl.uniform3fv(shader.uCamTarget, st.camera.ta);
    if(shader.uCamMat) gl.uniformMatrix3fv(shader.uCamMat, false, st.camera.cam);
    if(shader.uCamFocal) gl.uniform1f(shader.uCamFocal, st.camera.focal);
    if(shader.uViewProj) gl.uniformMatrix4fv(shader.uViewProj, false, st.camera.viewProj);
    if(shader.uPrevCamPos) gl.uniform3fv(shader.uPrevCamPos, st.prevCamera.ro);
    if(shader.uPrevCamTarget) gl.uniform3fv(shader.uPrevCamTarget, st.prevCamera.ta);
    if(shader.uPrevCamMat) gl.uniformMatrix3fv(shader.uPrevCamMat, false, st.prevCamera.cam);
    if(shader.uPrevCamFocal) gl.uniform1f(shader.uPrevCamFocal, st.prevCamera.focal);
    if(shader.uPrevViewProj) gl.uniformMatrix4fv(shader.uPrevViewProj, false, st.prevCamera.viewProj);
    if(shader.uCut) gl.uniform1f(shader.uCut, st.cut ? 1 : 0);
    if(shader.uWindActive) gl.uniform1f(shader.uWindActive, st.windActive);
    if(shader.uAnimTime) gl.uniform1f(shader.uAnimTime, st.animTime);
    if(shader.uPrevAnimTime) gl.uniform1f(shader.uPrevAnimTime, st.prevAnimTime);
    if(shader.uTimeDelta) gl.uniform1f(shader.uTimeDelta, st.dt);
    if(shader.uFrameSeed) gl.uniform1i(shader.uFrameSeed, st.frameSeed & 0x7fffffff);
    if(shader.uPathId) gl.uniform1i(shader.uPathId, PATH_IDS[st.path] ?? 0);
}
function draw(shader,destination,texture,index) {
    const w=destination?.w??canvas.width, h=destination?.h??canvas.height;
    gl.bindFramebuffer(gl.FRAMEBUFFER,destination?.fb??null);
    gl.viewport(0,0,w,h); gl.useProgram(shader.p);
    if(Array.isArray(texture)) {
        for(let i=0;i<texture.length;i++) {
            gl.activeTexture(gl.TEXTURE0+i);
            gl.bindTexture(gl.TEXTURE_2D,texture[i]??null);
            if(shader.ch?.[i]) gl.uniform1i(shader.ch[i],i);
        }
        gl.activeTexture(gl.TEXTURE0);
    } else {
        gl.activeTexture(gl.TEXTURE0);
        gl.bindTexture(gl.TEXTURE_2D,texture);
        if(shader.ch?.[0]) gl.uniform1i(shader.ch[0],0);
    }
    for(const [name,location] of shader.knobs) gl.uniform1f(location,parameters[name]);
    if(shader.res) gl.uniform3f(shader.res,w,h,1);
    if(shader.time) gl.uniform1f(shader.time,time);
    if(shader.frame) gl.uniform1i(shader.frame,index);
    if(shader.mouse) gl.uniform4f(shader.mouse,mouse[0]*w,mouse[1]*h,mouse[2]*w,mouse[3]*h);
    bindTemporalUniforms(shader, currentState);
    gl.drawArrays(gl.TRIANGLES,0,3);
}
function show() {
    if(scene.kind==='custom' && customInstance) {
        const st=currentState||updateFrameState(lastDt,false);
        st.mode=Number(modes.value||0);
        customInstance.render(st);
    } else if(scene.kind==='temporal' && temporalTargets) {
        if(!currentState) updateFrameState(lastDt,false);
        draw(image,null,[temporalTargets.c[0].tex, temporalTargets.a[0].tex, temporalTargets.b[0].tex, temporalTargets.a[1].tex],frame);
    } else {
        draw(image,null,targets.length?targets[0].tex:null,frame);
    }
    element('clock').value=scene.kind==='simulation' ? 'Step '+frame : time.toFixed(1)+' s';
}
function advanceSimulation(steps) {
    for(let i=0;i<steps;i++) {
        draw(buffer,targets[1],targets[0].tex,frame++);
        targets.reverse();
    }
}
function resetTemporalHistory() {
    if(!temporalTargets) return;
    for(const pair of [temporalTargets.a, temporalTargets.b, temporalTargets.c]) {
        for(const t of pair) {
            gl.bindFramebuffer(gl.FRAMEBUFFER,t.fb);
            gl.clearColor(0,0,0,0);
            gl.clear(gl.COLOR_BUFFER_BIT);
        }
    }
    gl.bindFramebuffer(gl.FRAMEBUFFER,null);
    historyReset=true; prevState=null;
}
function advanceTemporal(steps, forceCut=false, dt=lastDt) {
    for(let i=0;i<steps;i++) {
        const st=updateFrameState(dt, forceCut);
        draw(temporalPasses.a, temporalTargets.a[1], temporalTargets.a[0].tex, frame);
        temporalTargets.a.reverse();
        draw(temporalPasses.b, temporalTargets.b[1], [temporalTargets.a[0].tex, temporalTargets.a[1].tex], frame);
        temporalTargets.b.reverse();
        draw(temporalPasses.c, temporalTargets.c[1], [temporalTargets.a[0].tex, temporalTargets.c[0].tex, temporalTargets.b[0].tex, temporalTargets.a[1].tex], frame);
        temporalTargets.c.reverse();
        forceCut=false;
        if(i+1<steps){frame++; time+=dt;}
        void st;
    }
}
function solveRoom() {
    for(let bounce=0;bounce<4;bounce++){
        draw(buffer,targets[1],targets[0].tex,bounce);
        targets.reverse();
    }
}
function reset() {
    time=scene.time??0; frame=0; previous=0; prevState=null; historyReset=true;
    if(scene.kind==='simulation') {
        advanceSimulation(1);
    } else if(scene.kind==='temporal') {
        resetTemporalHistory();
        advanceTemporal(1,true,1/60);
    } else if(scene.kind==='custom') {
        const st=updateFrameState(1/60,true);
        customInstance?.reset?.(st);
    }
    show();
}
function disposeScene() {
    if (customInstance) { try{customInstance.dispose?.();}catch(_){} customInstance=null; }
    if (image?.p) gl.deleteProgram(image.p);
    if (buffer?.p && buffer.p!==temporalPasses?.a?.p) gl.deleteProgram(buffer.p);
    if (temporalPasses) {
        for(const s of Object.values(temporalPasses)) if(s?.p) gl.deleteProgram(s.p);
        temporalPasses=null;
    }
    for(const t of targets){gl.deleteTexture(t.tex);gl.deleteFramebuffer(t.fb);}
    image=null; buffer=null; targets=[]; temporalTargets=null;
    prevState=null; currentState=null; historyReset=true;
}
function load() {
    cancelAnimationFrame(nextFrame);
    disposeScene();
    resetCadence();
    scene=DATA.scenes[menu.value];
    const modeNames=scene.modeNames||diagnosticNames[menu.value]||{};
    modes.replaceChildren(...scene.modes.map(n=>new Option(n===0?'Final':(modeNames[n]??modeNames[String(n)]??'Debug '+n),n)));
    element('modeLabel').hidden=scene.modes.length<2;
    const hasPaths=scene.kind==='temporal'||scene.kind==='custom'||Boolean(scene.paths?.length);
    element('pathLabel').hidden=!hasPaths;
    if(hasPaths) {
        const allowed=scene.paths||['still','strafe','wind-only','disocclusion','cut'];
        pathSelect.replaceChildren(...allowed.map(p=>new Option(title(p),p)));
        pathSelect.value=scene.defaultPath||allowed[0];
    }
    element('step').hidden=playing;
    element('error').textContent='';
    element('hint').textContent=scene.hint||(
        scene.kind==='simulation'?'Drag across the image to seed the reaction.':
        scene.kind==='cache'?'Terrain height is baked once into a 1536 × 1536 texture.':
        scene.kind==='temporal'?'Select a camera path and diagnostic view to inspect reprojection and disocclusion.':'');
    element('reuseLabel').hidden=scene.kind!=='transfer';
    if(scene.kind==='transfer' && !gl.getExtension('EXT_color_buffer_float')){
        element('reuse').checked=false;element('reuse').disabled=true;
    }
    controls();
    if(scene.kind==='custom') {
        const factory=window.CUSTOM_RENDERERS[scene.renderer||menu.value];
        if(!factory) throw Error('Missing custom renderer: '+(scene.renderer||menu.value));
        const holder=element('controls');
        customInstance=factory({
            gl, canvas, scene, shaders:scene.shaders||{}, controlsEl:holder,
            onParameterChange:()=>{historyReset=true; if(!playing){updateFrameState(lastDt,true);} show();},
            setHint:txt=>{element('hint').textContent=txt;},
            setError:txt=>{element('error').textContent=txt;}
        });
        holder.hidden=!holder.childElementCount;
        image={p:customInstance.program||null};
    } else if(scene.kind==='temporal') {
        if(!gl.getExtension('EXT_color_buffer_float')) throw Error('This study requires floating-point render targets.');
        image=link(displaySource(),false,true);
        const passA=link(scene.bufferA,true,true);
        const passB=link(scene.bufferB,true,true);
        const passC=link(scene.bufferC,true,true);
        buffer=passA;
        temporalPasses={a:passA,b:passB,c:passC};
        allocTemporalTargets(canvas.width,canvas.height);
    } else {
        image=link(displaySource());
        if(scene.buffer && (scene.kind!=='transfer' || !element('reuse').disabled)){
            if(!gl.getExtension('EXT_color_buffer_float')) throw Error('This study requires floating-point render targets.');
            buffer=link(scene.buffer,scene.kind==='transfer');
            if(scene.kind==='transfer') {
                targets.push(target(canvas.width,canvas.height,true));refreshTransfer();
            } else if(scene.kind==='radiosity'){
                targets.push(target(20,4),target(20,4));
                solveRoom();
            } else {
                targets.push(target(scene.kind==='cache'?1536:320,scene.kind==='cache'?1536:180));
                if(scene.kind==='simulation') targets.push(target(320,180));
                else draw(buffer,targets[0],null,0);
            }
        }
    }
    mouse=[0,0,0,0]; reset(); nextFrame=requestAnimationFrame(tick);
}
function stepOnce(dt=1/60) {
    time+=dt;
    if(scene.kind==='simulation') {
        advanceSimulation(1);
    } else if(scene.kind==='temporal') {
        frame++;
        advanceTemporal(1,false,dt);
    } else if(scene.kind==='custom') {
        frame++;
        updateFrameState(dt,false);
    } else {
        frame++;
    }
    show();
}
function tick(now) {
    if(playing){
        if(previous) trackCadence(now-previous);
        const dt=previous?Math.min((now-previous)/1000,0.1):1/60;
        time+=previous?dt:0;
        if(scene.kind==='simulation') advanceSimulation(5);
        else if(scene.kind==='temporal') { if(previous){frame++; advanceTemporal(1,false,dt);} }
        else if(scene.kind==='custom') { if(previous){frame++; updateFrameState(dt,false);} }
        else frame++;
        show();
    }
    previous=now; nextFrame=requestAnimationFrame(tick);
}
function attempt(fn){try{fn();}catch(err){element('error').textContent=String(err);}}
menu.onchange=()=>attempt(()=>{location.hash=menu.value;load();});
modes.onchange=()=>attempt(()=>{
    if(scene.kind==='custom') {
        customInstance?.setMode?.(Number(modes.value));
    } else {
        const replacement=link(displaySource(),false,scene.kind==='temporal');
        gl.deleteProgram(image.p);image=replacement;
    }
    show();
});
pathSelect.onchange=()=>attempt(()=>{reset();});
element('play').onclick=()=>{
    playing=!playing;element('step').hidden=playing;
    element('play').textContent=playing?'Pause':'Play';
};
element('step').onclick=()=>attempt(()=>stepOnce(1/60));
element('save').onclick=()=>{
    show();canvas.toBlob(blob=>{
        if(!blob)return;
        const url=URL.createObjectURL(blob), link=document.createElement('a');
        link.href=url;link.download=menu.value+'-'+frame+'.png';link.click();
        setTimeout(()=>URL.revokeObjectURL(url),5000);
    },'image/png');
};
element('reset').onclick=()=>attempt(reset);
element('reuse').onchange=()=>attempt(()=>{
    const replacement=link(displaySource());gl.deleteProgram(image.p);image=replacement;
    refreshTransfer();show();
});
element('size').onchange=()=>attempt(()=>{
    const auto=element('size').value.startsWith('auto');
    resetCadence();
    resizeOutput(auto?640:Number(element('size').value));
    element('scale').hidden=!auto;
    element('scale').value=canvas.width+' × '+canvas.height;
    show();
});
function point(event) {
    const box=canvas.getBoundingClientRect();
    return [(event.clientX-box.left)/box.width,1-(event.clientY-box.top)/box.height];
}
canvas.onpointerdown=e=>{const p=point(e);mouse=[...p,Math.max(p[0],1e-5),p[1]];canvas.setPointerCapture(e.pointerId);};
canvas.onpointermove=e=>{const p=point(e);mouse[0]=p[0];mouse[1]=p[1];};
canvas.onpointerup=canvas.onpointercancel=()=>{mouse[2]=-Math.abs(mouse[2]);mouse[3]=-Math.abs(mouse[3]);};
canvas.addEventListener('webglcontextlost',e=>{e.preventDefault();cancelAnimationFrame(nextFrame);element('error').textContent='WebGL context lost. Waiting for restore.';});
canvas.addEventListener('webglcontextrestored',()=>location.reload());

window.VIEWER_API={
    setPlaying(flag){
        playing=Boolean(flag);element('step').hidden=playing;
        element('play').textContent=playing?'Pause':'Play';
    },
    setTime(t){ time=Number(t); },
    setSeed(s){ baseSeed=Number(s)>>>0; historyReset=true; },
    setPath(p){
        if(!pathSelect) return;
        pathSelect.value=p; historyReset=true; reset();
    },
    setMode(m){
        modes.value=String(m);
        modes.onchange();
    },
    setResolution(w,h){
        resizeOutput(Number(w), h!==undefined?Number(h):Math.round(Number(w)*9/16));
        if(scene.kind==='temporal' && !playing) reset();
        else show();
    },
    setCustomOption(k,v){
        customInstance?.setOption?.(k,v);
        historyReset=true;
        show();
    },
    reset(){ attempt(reset); },
    step(dt=1/60){ attempt(()=>stepOnce(dt)); },
    replay(pathName, numFrames, opts={}){
        this.setPlaying(false);
        if(opts.seed!==undefined) this.setSeed(opts.seed);
        if(opts.width!==undefined) this.setResolution(opts.width, opts.height);
        if(opts.mode!==undefined) this.setMode(opts.mode);
        if(pathName) pathSelect.value=pathName;
        const dt=opts.dt??1/60;
        reset();
        const trace=[];
        if(opts.onFrame) trace.push(opts.onFrame(this.getState()));
        for(let i=1;i<numFrames;i++){
            stepOnce(dt);
            if(opts.onFrame) trace.push(opts.onFrame(this.getState()));
        }
        return {frames:numFrames, state:this.getState(), trace};
    },
    getState(){
        const st=currentState;
        return {
            scene:menu.value, kind:scene?.kind||'single', path:currentPath(),
            frame, time, dt:lastDt, seed:baseSeed, frameSeed:st?.frameSeed??frameSeedFor(frame),
            cut:lastCut, width:canvas.width, height:canvas.height, mode:Number(modes.value||0),
            camera:st?.camera??null, prevCamera:st?.prevCamera??null,
            customStats:customInstance?.getStats?.()??null
        };
    },
    readCanvas(){
        const pixels=new Uint8Array(canvas.width*canvas.height*4);
        gl.bindFramebuffer(gl.FRAMEBUFFER,null);
        gl.readPixels(0,0,canvas.width,canvas.height,gl.RGBA,gl.UNSIGNED_BYTE,pixels);
        return pixels;
    },
    readTarget(which='accum'){
        let t=null;
        if(temporalTargets) {
            if(which==='raw'||which==='a') t=temporalTargets.a[0];
            else if(which==='meta'||which==='b') t=temporalTargets.b[0];
            else if(which==='accum'||which==='c') t=temporalTargets.c[0];
            else if(which==='prevRaw') t=temporalTargets.a[1];
            else if(which==='prevAccum') t=temporalTargets.c[1];
        }
        if(!t && typeof which==='number') t=targets[which];
        if(!t) throw Error('Unknown target: '+which);
        const buf=new Float32Array(t.w*t.h*4);
        gl.bindFramebuffer(gl.FRAMEBUFFER,t.fb);
        gl.readPixels(0,0,t.w,t.h,gl.RGBA,gl.FLOAT,buf);
        gl.bindFramebuffer(gl.FRAMEBUFFER,null);
        return buf;
    }
};

attempt(()=>{
    if(!gl)throw Error('WebGL2 is unavailable in this browser.');
    vs=compile(gl.VERTEX_SHADER,'#version 300 es\nvoid main(){vec2 p=vec2((gl_VertexID<<1)&2,gl_VertexID&2);gl_Position=vec4(2.*p-1.,0,1);}');
    load();
});
