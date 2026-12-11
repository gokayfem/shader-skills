const element = id => document.getElementById(id);
const canvas = element('view');
const gl = canvas.getContext('webgl2', {antialias:false, preserveDrawingBuffer:true});
const title = name => name.split('-').map(word=>word[0].toUpperCase()+word.slice(1)).join(' ');
const urlParams=new URLSearchParams(location.search);
const quality = element('quality');
const menu = element('scene'), modes = element('mode'), pathSelect = element('path');
for (const name of Object.keys(DATA.scenes).sort()) menu.add(new Option(DATA.scenes[name].title||title(name),name));
const requestedScene=location.hash.slice(1)||urlParams.get('scene');
menu.value = Object.hasOwn(DATA.scenes,requestedScene) ? requestedScene :
    (DATA.scenes['lensed-disk'] ? 'lensed-disk' : menu.options[0].value);
if(menu.options.length===1) {
    menu.parentElement.hidden=true;
    document.title=element('heading').textContent=menu.options[0].text;
}
let image, buffer, targets=[], passes=[], pipelineTargets={}, simTime=0, simAccum=0, frame=0, time=0, simClock=0, simStep=0, playing=urlParams.get('paused')!=='1', previous=0, nextFrame=0;
const CONTACT_FIXED_DT=1/60;
let mouse=[0,0,0,0], scene, vs, duct=null, terrainRenderer=null, terrainDrag=null;
let temporalPasses=null, temporalTargets=null, customInstance=null;
let baseSeed=1337, historyReset=true, lastDt=1/60, lastCut=true;
let currentState=null, prevState=null;
const adaptiveWidths=[320,480,640,800,960,1280];
let cadence=[], fastWindows=0, recoveryWindows=2;
let fpsFrames=0, fpsElapsed=0;
function resetFps(){
    fpsFrames=0; fpsElapsed=0; element('fps').value='';
}
function recordFrame(ms){
    if(document.hidden || ms<=0 || ms>=1000){resetFps();return;}
    fpsFrames++; fpsElapsed+=ms;
    if(fpsElapsed>=750){
        element('fps').value=Math.round(1000*fpsFrames/fpsElapsed)+' fps';
        fpsFrames=0; fpsElapsed=0;
    }
}
function resetCadence() {
    resetFps();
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
        if(!playing) advanceTemporal(1,true,1/60);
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
    'volumetric-clouds':[['COVERAGE','Cloud cover',0,1,0.48,0.01],['DENSITY','Extinction',0,32,18,0.5],['WIND','Wind speed',0,0.2,0.06,0.005],['EXPOSURE','Exposure',0.25,2.5,1,0.05]],
    'patinated-brass':[['SHUFFLE','Stochastic grain',0,1,1,1]],
    'curled-leaf':[['LAMP_ANGLE','Lamp angle',-3.15,3.15,0,0.05],['LAMP_POWER','Lamp intensity',0.5,5,2.2,0.1],['CAMERA_ARC','Camera orbit',-3.12,3.12,0.72,0.04]],
    'curled-leaf-transfer':[['LAMP_ANGLE','Lamp angle',-3.15,3.15,0,0.05],['LAMP_POWER','Lamp intensity',0.5,5,2.2,0.1],['CAMERA_ARC','Camera orbit',-3.12,3.12,0.72,0.04],['SH_WINDOW','SH window',0.5,1,1,0.02]],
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
    'seed-head-splats':[['CAMERA_TILT','Camera tilt (end-on)',0,1.57,0.22,0.02],['CAMERA_DIST','Camera distance (near-plane)',0.05,3.40,2.55,0.05],['LIGHT_ANGLE','Light azimuth',0,6.28,0.72,0.05],['MIN_FOOTPRINT','Min footprint (px)',0.20,1.60,0.42,0.02],['EXPOSURE','Exposure',0.40,2.40,1.18,0.02]],
    'reaction-diffusion':[['FEED','Feed',0.018,0.060,0.035,0.001],['KILL','Removal',0.045,0.070,0.061,0.001]],
    'tidal-inlet':[
        ['GATE_OPEN','Gate opening',0,1,1,0.05],
        ['TIDE_LEVEL','Tide level (m)',-0.1,1.1,0.52,0.05],
        ['BOUNDARY_MODE','Boundary mode',0,2,2,1],
        ['SEDIMENT_RATE','Sediment rate',0,2,0.35,0.05],
        ['INIT_MODE','Init mode',0,3,0,1],
        ['CAM_VIEW','Camera view',0,1,0,1]
    ],
    'temporal-slate-reed':[['WIND_STRENGTH','Wind strength',0,2,0.85,0.05],['RIPPLE_AMP','Water ripples',0,1.5,0.22,0.02]],
    'meadow-wind':[['WIND_STRENGTH','Wind strength',0,1.8,0.70,0.05],['LOD_BOUNDARY','LOD boundary (m)',3.0,18.0,9.5,0.25],['SUN_AZIMUTH','Sun azimuth',-3.14,3.14,0.78,0.05]],
    'grass-contact':[
        ['PROBE_MODE','Probe mode (0=path 1=manual)',0,1,0,1],
        ['PROBE_X','Probe X (m)',-100,100,0,0.1],
        ['PROBE_Z','Probe Z (m)',-100,100,6.0,0.1],
        ['WIND_STRENGTH','Wind strength',0,1.8,0.65,0.05],
        ['SUN_AZIMUTH','Sun azimuth',-3.14,3.14,0.75,0.05],
        ['SUN_ELEVATION','Sun elevation',0.06,1.3,0.42,0.02],
        ['CAM_YAW','Camera yaw',-3.14,3.14,0,0.05],
        ['CAM_PITCH','Camera pitch',0.05,0.85,0.24,0.02],
        ['CAM_DIST','Camera distance',2.0,18.0,6.0,0.2],
        ['LOD_BOUNDARY','LOD boundary (m)',3.0,18.0,9.5,0.25]
    ],
    'sparse-fog-transport':[['TRANSPORT_MODE','Transport (0 Brick 1 Naive 2 Quad)',0,2,0,1],['WORK_CAP','Work cap',16,128,64,16],['SIGMA_SCALE','Extinction scale',0.25,2,1,0.05],['SHAFT_GAIN','Sun shaft',0.2,2.5,1,0.05]],
    'sparse-volume-grid':[['TRANSPORT_MODE','Transport (0 Brick 1 Naive 2 Quad)',0,2,0,1],['WORK_CAP','Work cap',16,128,64,16],['SIGMA_SCALE','Extinction scale',0.25,2,1,0.05],['SHAFT_GAIN','Sun shaft',0.2,2.5,1,0.05]],
    'terrain-lod':[['SUN_ELEVATION','Sun elevation',0.04,1.25,0.28,0.02],['SUN_AZIMUTH','Sun azimuth',-3.14,3.14,0.85,0.04],['SNOW_LINE','Snow line',-2.0,8.0,4.2,0.1],['EXPOSURE','Exposure',0.4,2.4,1.15,0.05]],
    'salt-marsh':[['SEED','Seed',1,100,40,1],['TIDE','Tide (m)',-0.24,0.60,0.10,0.01],['FAILED_SEED','Failed seed (#664)',0,1,0,1],['SUN_ANGLE','Sun angle',-1.2,1.2,0.35,0.05],['CAMERA_YAW','Camera orbit',-1.0,1.0,0.0,0.05],['FLOOD_WAVE','Wave / flood',0.0,2.0,1.0,0.05]],
    'mesh-sdf-baker':[['GRID_RES','Grid resolution',16,128,64,4],['WALL_THICKNESS','Wall thickness',0.015,0.12,0.068,0.002],['STEP_MODE','Refined stepping',0,1,1,1],['CUTAWAY','Shell cutaway',0,1,0.35,0.05],['CAMERA_AZIMUTH','Camera orbit',0,6.28,0.46,0.02],['CAMERA_ELEV','Camera elevation',0.15,1.25,0.38,0.02],['LIGHT_ANGLE','Light azimuth',0,6.28,0.78,0.02]],
    'mesh-sdf-volume':[['WALL_THICKNESS','Wall thickness',0.015,0.12,0.068,0.002],['STEP_MODE','Refined stepping',0,1,1,1],['CUTAWAY','Shell cutaway',0,1,0.35,0.05],['CAMERA_AZIMUTH','Camera orbit',0,6.28,0.46,0.02],['CAMERA_ELEV','Camera elevation',0.15,1.25,0.38,0.02],['LIGHT_ANGLE','Light azimuth',0,6.28,0.78,0.02]],
    'jfa-2d-slice':[['SLICE_Z','Slice Z',-0.12,0.12,0.0,0.01],['WALL_THICKNESS','Wall thickness',0.015,0.12,0.068,0.002],['CUTAWAY','Lip cutaway',0,1,0.0,0.05]],
    'duct-smoke':[
        ['CAM_ANGLE','Camera orbit',0,6.28,0.46,0.02],
        ['CAM_PITCH','Camera elevation',0.05,1.25,0.36,0.02],
        ['CAM_ZOOM','Camera zoom',0.6,2.2,1.0,0.05],
        ['LIGHT_ANGLE','Light azimuth',0,6.28,2.35,0.02],
        ['LIGHT_ELEV','Light elevation',0.1,1.45,0.78,0.02],
        ['INLET_SPEED','Inlet jet speed',0.4,2.0,1.15,0.05],
        ['BAFFLE_LEN','Baffle reach',0,0.45,0.30,0.02],
        ['SOLVER_MODE','Solver (0=Jacobi, 1=MG)',0,1,1,1],
        ['GRID_SIZE','Grid (128 / 256)',128,256,128,128]
    ]
};
const diagnosticNames={
    'patinated-brass':{2:'Relief normals',5:'Grain / recess / patina'},
    'curled-leaf':{1:'Direct-only',2:'Indirect-only (bounce + trans)',3:'Reference (multi-ray)',4:'Analytic SH-L2',5:'Normals & veins',6:'Bounce & SH diagnostic'},
    'curled-leaf-transfer':{1:'Direct-only',2:'Indirect-only (bounce + trans)',3:'Reference (multi-ray)',4:'Coarse proxy (8×8)',5:'Order-3 SH transfer',6:'SH vs Reference error × 6'},
    'room-radiosity':{6:'Indirect radiance'},
    'kelp-passage':{3:'Kelp / wildlife / shafts'}, 'sponge-shelf':{2:'Surface normals'},
    'ribbed-wreck':{4:'Trace cost'}, 'pigment-chamber':{6:'Direct / left / right bounce'},
    'tide-observatory':{3:'Clouds / moon / coast'}, 'cloudline-forest':{4:'Branch refinement'},
    'woodland-edge':{3:'Fern / edge shrub / meadow flowers',5:'Root cover / moisture / crown silhouette'},
    'morpho':{3:'Scale return / pigment / veins'},
    'comb-jelly':{3:'Front / rear / thickness'},
    'lensed-disk':{3:'Direct / secondary disk'},
    'streamline-press':{2:'Flow direction and speed'},
    'seed-head-splats':{1:'Projected 2D ellipses',2:'Tangents & seed normals',3:'Filament IDs',4:'Hit cost & near-plane fade',5:'Integrated alpha & silhouette',6:'Split: splats (L) vs supersampled curves (R)'},
    'reaction-diffusion':{3:'Concentrations U and V'},
    'tidal-inlet':{1:'Water depth & surface',2:'Velocity & speed',3:'Bed elevation & delta',4:'Wetness & sediment',5:'Plan probe & gate'},
    'temporal-slate-reed':{1:'Raw (unaccumulated)',2:'Per-feature motion / correspondence',3:'Feature IDs (sky/slate/refl/reed)',4:'Depth & virtual reflection depth',5:'History age',6:'Rejection / disocclusion mask'},
    'meadow-wind':{3:'Near blades / far cover / contact',5:'Contact displacement / weight'},
    'grass-contact':{2:'Surface normals',3:'Near blades / far cover / contact',5:'Contact displacement / weight',6:'Sun key / sky fill / AO'},
    'sparse-fog-transport':{4:'Evaluation cost',5:'Optical depth',6:'Error vs quadrature'},
    'sparse-volume-grid':{4:'Evaluation cost',5:'Optical depth',6:'Error vs quadrature'},
    'terrain-lod':{1:'Neutral grayscale',2:'Surface normals',3:'Seam / LOD wireframe',4:'Patch LOD heatmap'},
    'salt-marsh':{1:'Sockets & water levels',2:'Surface normals',3:'Drainage reachability',4:'WavesMask & shore',5:'Levee clearance vs test tide',6:'Constraint failure inspector'},
    'mesh-sdf-baker':{1:'Distance slice contours',2:'Surface normals',3:'Analytic vs sampled & sign',4:'Step count / refinement',5:'World error & missed walls',6:'Lighting terms'},
    'mesh-sdf-volume':{1:'Atlas slice contours',2:'Atlas normals',3:'Sign disagreement',4:'Step count / refinement',5:'World error & missed walls',6:'Lighting terms'},
    'jfa-2d-slice':{1:'JFA distance contours',2:'Nearest-seed vectors',3:'Sign & seed check',4:'Absolute pixel error',5:'Over-1px artifact mask'},
    'duct-smoke':{2:'2D Density slice',3:'2D Velocity field',5:'Pressure & divergence'}
};
let parameters={};
const useTransfer=()=>scene?.kind==='transfer' && element('reuse').checked;
function refreshTransfer(){
    if(useTransfer()) draw(buffer,targets[0],null,0);
}
function displaySource(){
    const src=useTransfer()?scene.cachedImage:scene.image;
    const preset=scene.levels ? src.replace(/^(\s*#define\s+QUALITY\s+)\d+/m,(_,prefix)=>prefix+quality.value) : src;
    return preset.replace(/^(\s*#define\s+DEBUG_MODE\s+)\d+/m,(_,prefix)=>prefix+modes.value);
}
function controls(){
    parameters={};
    const holder=element('controls');holder.replaceChildren();
    const list=scene?.knobs || knobs[menu.value] || [];
    for(const [name,desc,min,max,initial,step] of list){
        const label=document.createElement('label'), slider=document.createElement('input'), value=document.createElement('output');
        slider.type='range'; Object.assign(slider,{min,max,step,value:initial});
        const seeded=urlParams.has(name)?Number(urlParams.get(name)):initial;
        const clamped=Number.isFinite(seeded)?Math.min(max,Math.max(min,seeded)):initial;
        slider.value=String(clamped);
        value.value=String(clamped);parameters[name]=clamped;
        slider.oninput=()=>{
            parameters[name]=Number(slider.value);value.value=slider.value;
            if(name==="INCLINATION")refreshTransfer();
            if(name==="PANEL_X" && scene.kind==="radiosity")solveRoom();
            if(scene.kind==="temporal"){historyReset=true; if(!playing) advanceTemporal(1,true);}
            if(scene.kind==="custom"){historyReset=true;}
            if(scene.kind==='salt-marsh' && (name==='SEED'||name==='FAILED_SEED')) solveSaltMarshScene();
            if(scene.kind==='sdf-volume' && (name==='WALL_THICKNESS'||name==='CUTAWAY')) bakeSdfVolume();
            if(scene.kind==='jfa') solveJFA();
            if(scene.kind==='fluid' && name==='BAFFLE_LEN') bakeDuctMask();
            if(scene.kind==='fluid' && name==='GRID_SIZE' && duct && parameters.GRID_SIZE!==duct.N) {initDuct(parameters.GRID_SIZE);reset();return;}
            show();
        };
        slider.dataset.param=name;
        label.append(desc,slider,value);holder.append(label);
    }
    holder.hidden=!holder.childElementCount;
}
function setParams(updates){
    for(const [k,v] of Object.entries(updates||{})){
        if(!(k in parameters)) continue;
        parameters[k]=Number(v);
        const slider=document.querySelector(`#controls input[data-param="${k}"]`);
        if(slider){slider.value=String(v);if(slider.nextElementSibling)slider.nextElementSibling.value=String(v);}
    }
}

function compile(type, code) {
    const shader=gl.createShader(type);
    gl.shaderSource(shader,code); gl.compileShader(shader);
    if (!gl.getShaderParameter(shader,gl.COMPILE_STATUS)) {
        const message=gl.getShaderInfoLog(shader); gl.deleteShader(shader); throw Error(message);
    }
    return shader;
}
function applyControls(source,live) {
    for(const [name,value] of Object.entries(parameters)) {
        const declaration=new RegExp('^([ \t]*)const\\s+float\\s+'+name+'\\s*=\\s*[-+]?(?:\\d+\\.?\\d*|\\.\\d+)(?:[eE][-+]?\\d+)?\\s*;','m');
        const literal=Number.isInteger(value)?value.toFixed(1):String(value);
        source=source.replace(declaration,(_,indent)=>indent+(live?'uniform float '+name+';':'const float '+name+' = '+literal+';'));
    }
    return source;
}
function link(source,preserveAlpha=false,viewerHost=false) {
    source=applyControls(source,true);
    const prelude=viewerHost?DATA.prelude.replace('#version 300 es','#version 300 es\n#define VIEWER_HOST 1'):DATA.prelude;
    const fs=compile(gl.FRAGMENT_SHADER,prelude+source+(preserveAlpha?"\nvoid main(){mainImage(st_FragColor,gl_FragCoord.xy);}":DATA.main));
    const p=gl.createProgram();
    gl.attachShader(p,vs); gl.attachShader(p,fs); gl.linkProgram(p); gl.deleteShader(fs);
    if (!gl.getProgramParameter(p,gl.LINK_STATUS)) {
        const message=gl.getProgramInfoLog(p); gl.deleteProgram(p); throw Error(message);
    }
    const loc = name=>gl.getUniformLocation(p,name);
    // Sampler units stay fixed for the lifetime of the program.
    const ch=[0,1,2,3].map(i=>loc('iChannel'+i));
    gl.useProgram(p);
    ch.forEach((location,i)=>{if(location) gl.uniform1i(location,i);});
    return {
        p, knobs:Object.keys(parameters).map(k=>[k,loc(k)]).filter(([,location])=>location),
        res:loc('iResolution'), frame:loc('iFrame'), time:loc('iTime'), mouse:loc('iMouse'),
        dt:loc('iTimeDelta'), chRes:loc('iChannelResolution'),
        ch, sizes:new Float32Array(12),
        uCamPos:loc('uCamPos'), uCamTarget:loc('uCamTarget'), uCamMat:loc('uCamMat'), uCamFocal:loc('uCamFocal'), uViewProj:loc('uViewProj'),
        uPrevCamPos:loc('uPrevCamPos'), uPrevCamTarget:loc('uPrevCamTarget'), uPrevCamMat:loc('uPrevCamMat'), uPrevCamFocal:loc('uPrevCamFocal'), uPrevViewProj:loc('uPrevViewProj'),
        uCut:loc('uCut'), uWindActive:loc('uWindActive'), uAnimTime:loc('uAnimTime'), uPrevAnimTime:loc('uPrevAnimTime'),
        uTimeDelta:loc('uTimeDelta'), uFrameSeed:loc('uFrameSeed'), uPathId:loc('uPathId')
    };
}
function makeTarget(w,h,format='RGBA16F',filter='LINEAR') {
    const tex=gl.createTexture(); gl.bindTexture(gl.TEXTURE_2D,tex);
    gl.texStorage2D(gl.TEXTURE_2D,1,format==='RGBA32F'?gl.RGBA32F:gl.RGBA16F,w,h);
    const glFilter=filter==='NEAREST'?gl.NEAREST:gl.LINEAR;
    for (const k of [gl.TEXTURE_MIN_FILTER,gl.TEXTURE_MAG_FILTER]) gl.texParameteri(gl.TEXTURE_2D,k,glFilter);
    for (const k of [gl.TEXTURE_WRAP_S,gl.TEXTURE_WRAP_T]) gl.texParameteri(gl.TEXTURE_2D,k,gl.CLAMP_TO_EDGE);
    const fb=gl.createFramebuffer(); gl.bindFramebuffer(gl.FRAMEBUFFER,fb);
    gl.framebufferTexture2D(gl.FRAMEBUFFER,gl.COLOR_ATTACHMENT0,gl.TEXTURE_2D,tex,0);
    if(gl.checkFramebufferStatus(gl.FRAMEBUFFER)!==gl.FRAMEBUFFER_COMPLETE) throw Error('Floating-point framebuffer unavailable.');
    return {tex,fb,w,h};
}
function target(w,h,fullPrecision=false) {
    return makeTarget(w,h,fullPrecision?'RGBA32F':'RGBA16F',fullPrecision?'NEAREST':'LINEAR');
}
function resolveTarget(ref) {
    if (!ref) return null;
    const [name, side] = String(ref).split('.');
    const entry = pipelineTargets[name];
    if (!entry) return null;
    return side === 'prev' ? entry.prev : entry.curr;
}
function drawPass(shader,destination,channels,stepIndex,simTimeVal,simDtVal) {
    const w=destination?.w??canvas.width, h=destination?.h??canvas.height;
    gl.bindFramebuffer(gl.FRAMEBUFFER,destination?.fb??null);
    gl.viewport(0,0,w,h); gl.useProgram(shader.p);
    bindChannels(shader,channels);
    for(const [name,location] of shader.knobs) gl.uniform1f(location,parameters[name]);
    if(shader.res) gl.uniform3f(shader.res,w,h,1);
    if(shader.time) gl.uniform1f(shader.time,simTimeVal);
    if(shader.dt) gl.uniform1f(shader.dt,simDtVal);
    if(shader.frame) gl.uniform1i(shader.frame,stepIndex);
    if(shader.mouse) gl.uniform4f(shader.mouse,mouse[0]*w,mouse[1]*h,mouse[2]*w,mouse[3]*h);
    gl.drawArrays(gl.TRIANGLES,0,3);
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
function uploadFloatTexture(existing,w,h,internalFormat,filter,data) {
    const tex=existing||gl.createTexture();
    gl.bindTexture(gl.TEXTURE_2D,tex);
    gl.texImage2D(gl.TEXTURE_2D,0,internalFormat,w,h,0,gl.RGBA,gl.FLOAT,data);
    for (const k of [gl.TEXTURE_MIN_FILTER,gl.TEXTURE_MAG_FILTER]) gl.texParameteri(gl.TEXTURE_2D,k,filter);
    for (const k of [gl.TEXTURE_WRAP_S,gl.TEXTURE_WRAP_T]) gl.texParameteri(gl.TEXTURE_2D,k,gl.CLAMP_TO_EDGE);
    return {tex,fb:null,w,h};
}
function solveSaltMarshScene() {
    if (typeof SaltMarshSolver==='undefined') return;
    const useFailed=Number(parameters.FAILED_SEED)>=0.5;
    const seed=useFailed?SaltMarshSolver.PUBLISHED_FAILED_SEED:Math.round(Number(parameters.SEED)||40);
    const res=SaltMarshSolver.solveSaltMarsh(seed,{includeTextures:true});
    window.LAST_SALT_MARSH_SOLVE=res;
    const t=res.textures;
    targets[0]=uploadFloatTexture(targets[0]?.tex,t.fieldWidth,t.fieldHeight,gl.RGBA16F,gl.LINEAR,t.fieldTex);
    targets[1]=uploadFloatTexture(targets[1]?.tex,t.cellWidth,t.cellHeight,gl.RGBA32F,gl.NEAREST,t.cellTex);
    if (res.ok) {
        const v=res.verification;
        element('hint').textContent='Seed '+seed+' solved: '+v.channelCells+' connected channel cells (100% reach estuary outlet), '+v.leveeCells+' dry levees (min crest '+t.minLeveeCrest.toFixed(2)+' m > test tide '+SaltMarshSolver.DATUM.TEST_TIDE.toFixed(2)+' m).';
    } else {
        const f=res.failure;
        element('hint').textContent='FAILED seed #'+seed+' ['+f.constraint+'] at cell ('+f.failingCell.col+','+f.failingCell.row+'): '+f.reason;
    }
}
function bindChannels(shader,channels) {
    const array=Array.isArray(channels);
    if(shader.chRes) shader.sizes.fill(0);
    for(let i=0;i<4;i++) {
        const t=array?channels[i]:(i===0?channels:null);
        if(shader.ch[i]) {
            gl.activeTexture(gl.TEXTURE0+i);
            gl.bindTexture(gl.TEXTURE_2D,t?.tex??t??null);
        }
        if(shader.chRes && t) {
            shader.sizes[3*i]=t.w??0;
            shader.sizes[3*i+1]=t.h??0;
            shader.sizes[3*i+2]=1;
        }
    }
    if(shader.ch[1]||shader.ch[2]||shader.ch[3]) gl.activeTexture(gl.TEXTURE0);
    if(shader.chRes) gl.uniform3fv(shader.chRes,shader.sizes);
}
function draw(shader,destination,texture,index) {
    const w=destination?.w??canvas.width, h=destination?.h??canvas.height;
    gl.bindFramebuffer(gl.FRAMEBUFFER,destination?.fb??null);
    gl.viewport(0,0,w,h); gl.useProgram(shader.p);
    bindChannels(shader,texture);
    for(const [name,location] of shader.knobs) gl.uniform1f(location,parameters[name]);
    if(shader.res) gl.uniform3f(shader.res,w,h,1);
    if(shader.time) gl.uniform1f(shader.time,time);
    if(shader.dt) gl.uniform1f(shader.dt,lastDt);
    if(shader.frame) gl.uniform1i(shader.frame,index);
    if(shader.mouse) gl.uniform4f(shader.mouse,mouse[0]*w,mouse[1]*h,mouse[2]*w,mouse[3]*h);
    bindTemporalUniforms(shader, currentState);
    gl.drawArrays(gl.TRIANGLES,0,3);
}
function clearTarget(t) {
    gl.bindFramebuffer(gl.FRAMEBUFFER,t.fb);
    gl.clearColor(0,0,0,0);
    gl.clear(gl.COLOR_BUFFER_BIT);
}
function destroyDuct() {
    if(!duct) return;
    for(const pr of Object.values(duct.progs)) gl.deleteProgram(pr.p);
    const del=t=>{if(t){gl.deleteTexture(t.tex);gl.deleteFramebuffer(t.fb);}};
    for(const t of [...duct.vel,...duct.dye,duct.diag,...duct.maskLevels,...duct.rhsLevels,...duct.resLevels]) del(t);
    for(const pair of duct.pLevels) pair.forEach(del);
    duct=null;
}
function allocateDuctTargets(N) {
    const del=t=>{if(t){gl.deleteTexture(t.tex);gl.deleteFramebuffer(t.fb);}};
    if(duct){
        for(const t of [...duct.vel,...duct.dye,duct.diag,...duct.maskLevels,...duct.rhsLevels,...duct.resLevels]) del(t);
        for(const pair of duct.pLevels) pair.forEach(del);
    }
    const levels=[];
    for(let nl=N; nl>=16; nl>>=1) levels.push(nl);
    duct.N=N; duct.levels=levels;
    duct.vel=[target(N,N,true),target(N,N,true)];
    duct.dye=[target(N,N,true),target(N,N,true)];
    duct.diag=target(N,N,true);
    duct.maskLevels=levels.map(nl=>target(nl,nl,true));
    duct.pLevels=levels.map(nl=>[target(nl,nl,true),target(nl,nl,true)]);
    duct.rhsLevels=levels.map(nl=>target(nl,nl,true));
    duct.resLevels=levels.map(nl=>target(nl,nl,true));
}
function bakeDuctMask() {
    if(!duct) return;
    draw(duct.progs.mask,duct.maskLevels[0],null,0);
    for(let l=0;l<duct.levels.length-1;l++){
        draw(duct.progs['mg-coarsen'],duct.maskLevels[l+1],duct.maskLevels[l],0);
    }
}
function initDuct(N) {
    if(!duct){
        duct={progs:{},vel:[],dye:[],diag:null,maskLevels:[],pLevels:[],rhsLevels:[],resLevels:[],levels:[],N:0};
        for(const [k,src] of Object.entries(scene.passes)) duct.progs[k]=link(src,true);
    }
    allocateDuctTargets(N);
    bakeDuctMask();
}
function vCycleDuct(l) {
    const p=duct.pLevels[l], rhs=duct.rhsLevels[l], mask=duct.maskLevels[l], res=duct.resLevels[l];
    const smooth=duct.progs.smooth;
    if(l===duct.levels.length-1){
        for(let s=0;s<48;s++){
            draw(smooth,p[1],[p[0],rhs,mask],1); p.reverse();
            draw(smooth,p[1],[p[0],rhs,mask],2); p.reverse();
        }
        return;
    }
    for(let s=0;s<2;s++){
        draw(smooth,p[1],[p[0],rhs,mask],1); p.reverse();
        draw(smooth,p[1],[p[0],rhs,mask],2); p.reverse();
    }
    draw(duct.progs.residual,res,[p[0],rhs,mask],0);
    draw(duct.progs.restrict,duct.rhsLevels[l+1],[res,duct.maskLevels[l+1],mask],0);
    clearTarget(duct.pLevels[l+1][0]);
    vCycleDuct(l+1);
    draw(duct.progs.prolongate,p[1],[p[0],duct.pLevels[l+1][0],mask,duct.maskLevels[l+1]],0);
    p.reverse();
    for(let s=0;s<2;s++){
        draw(smooth,p[1],[p[0],rhs,mask],2); p.reverse();
        draw(smooth,p[1],[p[0],rhs,mask],1); p.reverse();
    }
}
function solveDuctPressure(mode, iterations) {
    clearTarget(duct.pLevels[0][0]);
    if(mode===0){
        const p=duct.pLevels[0], rhs=duct.rhsLevels[0], mask=duct.maskLevels[0];
        for(let i=0;i<iterations;i++){
            draw(duct.progs.smooth,p[1],[p[0],rhs,mask],0); p.reverse();
        }
    } else {
        for(let c=0;c<iterations;c++) vCycleDuct(0);
    }
}
function stepDuct(steps, customSolve) {
    for(let i=0;i<steps;i++){
        draw(buffer,duct.vel[1],[duct.vel[0],duct.dye[0],duct.maskLevels[0]],frame); duct.vel.reverse();
        draw(duct.progs['advect-dye'],duct.dye[1],[duct.dye[0],duct.vel[0],duct.maskLevels[0]],frame); duct.dye.reverse();
        draw(duct.progs.divergence,duct.rhsLevels[0],[duct.vel[0],duct.maskLevels[0]],0);
        if(customSolve) customSolve();
        else {
            const mg=Math.round(parameters.SOLVER_MODE)===1;
            solveDuctPressure(mg?1:0, mg?4:28);
        }
        draw(duct.progs.project,duct.vel[1],[duct.vel[0],duct.pLevels[0][0],duct.maskLevels[0]],0); duct.vel.reverse();
        draw(duct.progs.divergence,duct.diag,[duct.vel[0],duct.maskLevels[0],duct.pLevels[0][0],duct.rhsLevels[0]],1);
        frame++;
    }
}
function show() {
    if (scene.kind==='pipeline') {
        const channels=[null,null,null,null];
        for (const [slot,ref] of Object.entries(scene.displayReads||{})) {
            const idx=Number(slot.replace('iChannel',''));
            if (idx>=0 && idx<4) channels[idx]=resolveTarget(ref);
        }
        drawPass(image,null,channels,simStep,simTime,scene.clock?.fixedDt??(1/60));
        element('clock').value='Step '+Math.max(0,simStep-1)+' · '+simTime.toFixed(2)+' s';
        return;
    }
    if (scene?.kind==='mesh-terrain' && terrainRenderer) {
        terrainRenderer.render(time,parameters);
        const st=window.__terrainDebug.getState();
        element('tStats').value=st.patchCount+' patches · '+st.triangleCount.toLocaleString()+' tris · LOD '+st.minLod+'–'+st.maxLod;
        element('clock').value=time.toFixed(1)+' s';
        return;
    }
    if(scene.kind==='custom' && customInstance) {
        const st=currentState||updateFrameState(lastDt,false);
        st.mode=Number(modes.value||0);
        customInstance.render(st);
    } else if(scene.kind==='temporal' && temporalTargets) {
        if(!currentState) updateFrameState(lastDt,false);
        draw(image,null,[temporalTargets.c[0], temporalTargets.a[0], temporalTargets.b[0], temporalTargets.a[1]],frame);
    } else if(scene.kind==='salt-marsh' && targets.length>=2) {
        draw(image,null,targets,frame);
    } else if(scene.kind==='fluid' && duct) {
        draw(image,null,[duct.dye[0],duct.vel[0],duct.diag,duct.maskLevels[0]],frame);
    } else {
        draw(image,null,targets[0]??null,frame);
    }
    element('clock').value=['simulation','contact','fluid'].includes(scene.kind) ? 'Step '+frame : time.toFixed(1)+' s';
}
function stepPipeline(dtOverride) {
    const dt=dtOverride??scene.clock?.fixedDt??(1/60);
    for (const t of Object.values(pipelineTargets)) {
        if (t.pingPong) {
            const tmp=t.prev; t.prev=t.curr; t.curr=tmp;
        }
    }
    for (const pass of passes) {
        const channels=[null,null,null,null];
        for (const [slot,ref] of Object.entries(pass.reads||{})) {
            const idx=Number(slot.replace('iChannel',''));
            if (idx>=0 && idx<4) channels[idx]=resolveTarget(ref);
        }
        drawPass(pass.shader,resolveTarget(pass.write),channels,simStep,simTime,dt);
    }
    if (simStep>0) simTime+=dt;
    simStep++;
    frame=simStep;
    time=simTime;
}
function advanceSimulation(steps, dtOverride) {
    if (scene.kind==='pipeline') {
        for(let i=0;i<steps;i++) stepPipeline(dtOverride);
        return;
    }
    for(let i=0;i<steps;i++) {
        if(scene.kind==='contact'){
            time=simStep*CONTACT_FIXED_DT;
            draw(buffer,targets[1],targets[0],simStep);
            simStep++;
            frame=simStep;
            simClock=Math.max(0,simStep-1)*CONTACT_FIXED_DT;
            time=Math.max(0,simStep-1)*CONTACT_FIXED_DT;
        } else {
            draw(buffer,targets[1],targets[0],frame++);
        }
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
        draw(temporalPasses.a, temporalTargets.a[1], temporalTargets.a[0], frame);
        temporalTargets.a.reverse();
        draw(temporalPasses.b, temporalTargets.b[1], [temporalTargets.a[0], temporalTargets.a[1]], frame);
        temporalTargets.b.reverse();
        draw(temporalPasses.c, temporalTargets.c[1], [temporalTargets.a[0], temporalTargets.c[0], temporalTargets.b[0], temporalTargets.a[1]], frame);
        temporalTargets.c.reverse();
        forceCut=false;
        if(i+1<steps){frame++; time+=dt;}
        void st;
    }
}
function resizeGrid(width, height) {
    if (scene.kind!=='pipeline') return;
    for (const [name,t] of Object.entries(pipelineTargets)) {
        for (const buf of t.bufs) {
            gl.deleteTexture(buf.tex);
            gl.deleteFramebuffer(buf.fb);
        }
        const spec=scene.targets[name];
        const b0=makeTarget(width,height,spec.format||'RGBA32F',spec.filter||'NEAREST');
        const b1=t.pingPong?makeTarget(width,height,spec.format||'RGBA32F',spec.filter||'NEAREST'):b0;
        t.w=width; t.h=height;
        t.bufs=t.pingPong?[b0,b1]:[b0];
        t.prev=b0; t.curr=b1;
    }
    reset();
}
function readTarget(ref) {
    const t=resolveTarget(ref.includes('.')?ref:ref+'.curr');
    if (!t) throw Error('Unknown target: '+ref);
    gl.bindFramebuffer(gl.FRAMEBUFFER,t.fb);
    const data=new Float32Array(t.w*t.h*4);
    gl.readPixels(0,0,t.w,t.h,gl.RGBA,gl.FLOAT,data);
    if (gl.getError()!==gl.NO_ERROR) throw Error('Target readback failed: '+ref);
    return {width:t.w,height:t.h,data};
}
function stepDisplay(dt) {
    if(scene.kind==='contact'){
        simClock+=Math.max(0,dt);
        const targetSteps=Math.floor((simClock+1e-9)/CONTACT_FIXED_DT)+1;
        const needed=Math.max(0,targetSteps-simStep);
        if(needed>0) advanceSimulation(needed);
        return needed;
    }
    time+=dt;
    if(scene.kind==='simulation') advanceSimulation(1); else frame++;
    return 1;
}
function readContactField() {
    if(!targets.length) return null;
    const t=targets[0];
    gl.bindFramebuffer(gl.FRAMEBUFFER,t.fb);
    const out=new Float32Array(t.w*t.h*4);
    gl.readPixels(0,0,t.w,t.h,gl.RGBA,gl.FLOAT,out);
    if(gl.getError()!==gl.NO_ERROR) throw Error('Contact field readback failed');
    return out;
}
function solveRoom() {
    for(let bounce=0;bounce<4;bounce++){
        draw(buffer,targets[1],targets[0],bounce);
        targets.reverse();
    }
}
function bakeSdfVolume() {
    if(scene.kind==='sdf-volume' && buffer && targets.length) {
        draw(buffer,targets[0],null,0);
    }
}
function solveJFA() {
    if(scene.kind!=='jfa' || !buffer || targets.length<2) return;
    for(let pass=0;pass<10;pass++){
        draw(buffer,targets[1],pass===0?null:targets[0],pass);
        targets.reverse();
    }
}
function reset() {
    time=scene.time??0; frame=0; lastDt=1/60; previous=0; prevState=null; historyReset=true; simTime=0; simAccum=0; simClock=0; simStep=0;
    if(scene.kind==='simulation' || scene.kind==='contact') {
        advanceSimulation(1);
    } else if(scene.kind==='pipeline') {
        stepPipeline();
    } else if(scene.kind==='temporal') {
        resetTemporalHistory();
        advanceTemporal(1,true,1/60);
    } else if(scene.kind==='custom') {
        const st=updateFrameState(1/60,true);
        customInstance?.reset?.(st);
    } else if(scene.kind==='fluid' && duct) {
        for(const t of [...duct.vel,...duct.dye,duct.diag,...duct.rhsLevels,...duct.resLevels]) clearTarget(t);
        for(const pair of duct.pLevels) pair.forEach(clearTarget);
        stepDuct(1);
    }
    if(scene.kind==='mesh-terrain' && terrainRenderer) {
        terrainRenderer.setState({yawOffset:0,pitchOffset:0,distScale:1.0,customCamera:null});
    }
    show();
}
function syncTerrainUI() {
    if (!terrainRenderer) return;
    const s = terrainRenderer.state;
    time = s.time;
    element('tMode').value = s.mode === 0 ? 'flat' : 'sphere';
    element('tPreset').value = s.preset;
    element('tLight').value = String(s.lightMode);
    element('tFreeze').checked = s.freezeLOD;
    modes.value = String(s.debugMode);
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
    cancelAnimationFrame(nextFrame); nextFrame=0;
    if(terrainRenderer){terrainRenderer.dispose();terrainRenderer=null;image=null;terrainDrag=null;}
    destroyDuct();
    for(const pass of passes) gl.deleteProgram(pass.shader.p);
    for(const t of Object.values(pipelineTargets)) for(const b of t.bufs){gl.deleteTexture(b.tex);gl.deleteFramebuffer(b.fb);}
    passes=[];pipelineTargets={};
    disposeScene();
    resetCadence();
    scene=DATA.scenes[menu.value];
    const modeNames=scene.modeNames||diagnosticNames[menu.value]||scene.labels||{};
    const levels=scene.levels||[];
    const names=scene.qualityLabels||{1:'Interactive',2:'Balanced',3:'Still'};
    quality.replaceChildren(...levels.map(n=>new Option(names[n]||'Level '+n,n)));
    element('qualityLabel').hidden=levels.length<2;
    const requested=urlParams.has('quality')?Number(urlParams.get('quality')):null;
    if(levels.length) quality.value=String(levels.includes(requested)?requested:scene.quality);
    modes.replaceChildren(...scene.modes.map(n=>new Option(n===0?'Final':(modeNames[n]??modeNames[String(n)]??'Debug '+n),n)));
    element('modeLabel').hidden=scene.modes.length<2;
    const hasPaths=scene.kind==='temporal'||scene.kind==='custom'||Boolean(scene.paths?.length);
    element('pathLabel').hidden=!hasPaths;
    if(hasPaths) {
        const allowed=scene.paths||['still','strafe','wind-only','disocclusion','cut'];
        pathSelect.replaceChildren(...allowed.map(p=>new Option(title(p),p)));
        pathSelect.value=scene.defaultPath||allowed[0];
    }
    element('play').textContent=playing?'Pause':'Play';
    element('step').hidden=playing;
    element('error').textContent='';
    element('terrainBar').hidden=scene.kind!=='mesh-terrain';
    element('hint').textContent=scene.hint || ({
        'simulation':'Drag across the image to seed the reaction.',
        'cache':'Terrain height is baked once into a 1536 × 1536 texture.',
        'temporal':'Select a camera path and diagnostic view to inspect reprojection and disocclusion.',
        'leaf-transfer':'Front & back real SH (L=0..3) irradiance transfer is baked once into a 512 × 64 RGBA16F atlas. Drag to orbit camera.',
        'contact':'World-anchored toroidal contact field (128×128, fixed 60 Hz steps). Use controls to move/teleport probe or orbit.',
        'volume-grid':'64 × 32 × 32 density lattice and +1-padded 16 × 8 × 8 brick majorants baked once into a 512 × 256 RGBA32F atlas.',
        'mesh-terrain':'Drag to orbit, scroll to zoom. Toggle Freeze LOD to inspect static 2:1 transitions across seams, cube edges and corners.',
        'sdf-volume':'128 × 64 × 64 isotropic mesh SDF is baked into a 1024 × 512 RGBA16F Z-slice atlas; adjust wall thickness or stepping to inspect thin-wall errors.',
        'jfa':'2D Jump Flooding (JFA+1) runs 10 nearest-seed passes on a 256 × 256 RGBA32F slice; compare left (JFA) vs right (exact).',
        'fluid':'2D MAC staggered-grid fluid solver with multigrid V-cycle extruded into a 3D glass duct.',
    })[scene.kind] || '';
    element('reuseLabel').hidden=scene.kind!=='transfer';
    element('source').hidden=Boolean(scene.kind);
    if(scene.kind==='transfer' && !gl.getExtension('EXT_color_buffer_float')){
        element('reuse').checked=false;element('reuse').disabled=true;
    }
    controls();
    const reqMode=urlParams.get('mode');
    if(reqMode!==null && scene.modes.includes(Number(reqMode))) modes.value=String(Number(reqMode));
    if(scene.kind==='mesh-terrain') {
        terrainRenderer=TerrainLOD.createTerrainRenderer(gl,{skyVert:scene.skyVert,skyFrag:scene.skyFrag,terrainVert:scene.vert,terrainFrag:scene.image});
        image={p:terrainRenderer.program};
        window.__terrainDebug=terrainRenderer.getDebugAPI();
        window.__terrainRenderHook=()=>{syncTerrainUI();show();};
        const initOpts={};
        if(urlParams.has('mode')) initOpts.mode=urlParams.get('mode');
        if(urlParams.has('preset')) initOpts.preset=urlParams.get('preset');
        if(urlParams.has('freezeLOD')) initOpts.freezeLOD=urlParams.get('freezeLOD')==='1'||urlParams.get('freezeLOD')==='true';
        if(urlParams.has('light')) initOpts.lightMode=urlParams.get('light');
        if(urlParams.has('debug')) initOpts.debugMode=Number(urlParams.get('debug'));
        terrainRenderer.setState(initOpts);
        syncTerrainUI();
        mouse=[0,0,0,0]; reset(); scheduleFrame();
        return;
    }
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
        if(scene.kind==='pipeline'){
            if(!gl.getExtension('EXT_color_buffer_float')) throw Error('This study requires floating-point render targets.');
            for (const [name, spec] of Object.entries(scene.targets||{})) {
                const w=spec.width||256, h=spec.height||144;
                const fmt=spec.format||'RGBA32F', flt=spec.filter||'NEAREST', pp=spec.pingPong!==false;
                const b0=makeTarget(w,h,fmt,flt), b1=pp?makeTarget(w,h,fmt,flt):b0;
                pipelineTargets[name]={spec,w,h,pingPong:pp,bufs:pp?[b0,b1]:[b0],prev:b0,curr:b1};
            }
            passes=(scene.passes||[]).map(spec=>({
                name:spec.name, reads:spec.reads||{}, write:spec.write,
                shader:link(spec.source, spec.preserveAlpha!==false)
            }));
        } else if(scene.kind==='salt-marsh') {
            solveSaltMarshScene();
        } else if(scene.buffer && (scene.kind!=='transfer' || !element('reuse').disabled)){
            if(!gl.getExtension('EXT_color_buffer_float')) throw Error('This study requires floating-point render targets.');
            buffer=link(scene.buffer,['transfer','leaf-transfer','contact','fluid','jfa'].includes(scene.kind));
            if(scene.kind==='transfer') {
                targets.push(target(canvas.width,canvas.height,true));refreshTransfer();
            } else if(scene.kind==='radiosity'){
                targets.push(target(20,4),target(20,4));
                solveRoom();
            } else if(scene.kind==='leaf-transfer'){
                targets.push(target(512,64));
                draw(buffer,targets[0],null,0);
            } else if(scene.kind==='contact'){
                targets.push(target(128,129,true),target(128,129,true));
            } else if(scene.kind==='volume-grid'){
                targets.push(target(512,256,true));
                draw(buffer,targets[0],null,0);
            } else if(scene.kind==='sdf-volume'){
                targets.push(target(1024,512));
                bakeSdfVolume();
            } else if(scene.kind==='jfa'){
                targets.push(target(256,256,true),target(256,256,true));
                solveJFA();
            } else if(scene.kind==='fluid'){
                initDuct(parameters.GRID_SIZE||128);
            } else {
                targets.push(target(scene.kind==='cache'?1536:320,scene.kind==='cache'?1536:180));
                if(scene.kind==='simulation') targets.push(target(320,180));
                else draw(buffer,targets[0],null,0);
            }
        }
    }
    mouse=[0,0,0,0]; reset(); scheduleFrame();
}
function stepOnce(dt=1/60) {
    lastDt=dt;
    if(scene.kind==='pipeline'){stepPipeline();show();return;}
    if(scene.kind==='contact'){stepDisplay(dt);show();return;}
    if(scene.kind==='fluid'){time+=dt;stepDuct(1);show();return;}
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
function scheduleFrame() {
    if(playing && !nextFrame) nextFrame=requestAnimationFrame(tick);
}
function setPlaying(flag) {
    playing=Boolean(flag);
    element('step').hidden=playing;
    element('play').textContent=playing?'Pause':'Play';
    if(!playing) {
        cancelAnimationFrame(nextFrame);
        nextFrame=0;
        previous=0; resetFps();
    }
    scheduleFrame();
}
function tick(now) {
    nextFrame=0;
    if(playing){
        if(previous){recordFrame(now-previous);trackCadence(now-previous);}
        const dtRaw=previous?(now-previous)/1000:0;
        if(scene.kind==='pipeline'){
            const clock=scene.clock||{fixedDt:1/60,substepsPerFrame:1,maxFrameDt:0.05};
            const dt=Math.min(dtRaw,clock.maxFrameDt??0.05);
            simAccum+=dt;
            let count=0;
            const maxSub=clock.substepsPerFrame??1, fixedDt=clock.fixedDt??(1/60);
            while(simAccum>=fixedDt && count<maxSub){
                stepPipeline(fixedDt);
                simAccum-=fixedDt;
                count++;
            }
            if(count===maxSub && simAccum>fixedDt) simAccum=0;
        } else if(scene.kind==='contact') {
            stepDisplay(Math.min(dtRaw,0.1));
        } else {
        const dt=previous?Math.min((now-previous)/1000,0.1):1/60;
        lastDt=dt;
        time+=previous?dt:0;
        if(scene.kind==='simulation') advanceSimulation(5);
        else if(scene.kind==='temporal') { if(previous){frame++; advanceTemporal(1,false,dt);} }
        else if(scene.kind==='custom') { if(previous){frame++; updateFrameState(dt,false);} }
        else if(scene.kind==='fluid') stepDuct(1);
        else frame++;
        }
        show();
    }
    previous=now; scheduleFrame();
}
function attempt(fn){try{fn();}catch(err){element('error').textContent=String(err);}}
menu.onchange=()=>attempt(()=>{location.hash=menu.value;load();});
modes.onchange=quality.onchange=()=>attempt(()=>{
    resetCadence();
    if(scene.kind==='mesh-terrain'){terrainRenderer.setState({debugMode:Number(modes.value)});show();return;}
    if(scene.kind==='custom') {
        customInstance?.setMode?.(Number(modes.value));
    } else {
        const replacement=link(displaySource(),false,scene.kind==='temporal');
        gl.deleteProgram(image.p);image=replacement;
    }
    show();
});
pathSelect.onchange=()=>attempt(()=>{reset();});
element('tMode').onchange=()=>attempt(()=>{if(terrainRenderer){terrainRenderer.setState({mode:element('tMode').value,customCamera:null});show();}});
element('tPreset').onchange=()=>attempt(()=>{if(terrainRenderer){terrainRenderer.setState({preset:element('tPreset').value,yawOffset:0,pitchOffset:0,distScale:1,customCamera:null});show();}});
element('tLight').onchange=()=>attempt(()=>{if(terrainRenderer){terrainRenderer.setState({lightMode:Number(element('tLight').value)});show();}});
element('tFreeze').onchange=()=>attempt(()=>{if(terrainRenderer){terrainRenderer.setState({freezeLOD:element('tFreeze').checked});show();}});
element('play').onclick=()=>setPlaying(!playing);
element('step').onclick=()=>attempt(()=>stepOnce(1/60));
function download(blob,extension){
    if(!blob)return;
    const url=URL.createObjectURL(blob), link=document.createElement('a');
    link.href=url;link.download=menu.value+'-'+frame+'.'+extension;link.click();
    setTimeout(()=>URL.revokeObjectURL(url),5000);
}
element('save').onclick=()=>{show();canvas.toBlob(blob=>download(blob,'png'),'image/png');};
element('source').onclick=()=>{
    // Only single-pass scenes have all of their inputs in one paste-ready file.
    const source=applyControls(displaySource(),false);
    download(new Blob([source],{type:'text/plain'}),'glsl');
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
canvas.onpointerdown=e=>{const p=point(e);mouse=[...p,Math.max(p[0],1e-5),p[1]];if(scene?.kind==='mesh-terrain'&&terrainRenderer){terrainDrag={x:p[0],y:p[1],yaw:terrainRenderer.state.yawOffset,pitch:terrainRenderer.state.pitchOffset};}canvas.setPointerCapture(e.pointerId);};
canvas.onpointermove=e=>{const p=point(e);mouse[0]=p[0];mouse[1]=p[1];if(terrainDrag&&terrainRenderer){terrainRenderer.setState({yawOffset:terrainDrag.yaw+(p[0]-terrainDrag.x)*3.0,pitchOffset:Math.max(-1.0,Math.min(1.0,terrainDrag.pitch-(p[1]-terrainDrag.y)*2.0)),customCamera:null});show();}};
canvas.onpointerup=canvas.onpointercancel=()=>{terrainDrag=null;mouse[2]=-Math.abs(mouse[2]);mouse[3]=-Math.abs(mouse[3]);};
canvas.addEventListener('wheel',e=>{if(scene?.kind==='mesh-terrain'&&terrainRenderer){e.preventDefault();terrainRenderer.setState({distScale:Math.max(0.15,Math.min(2.5,terrainRenderer.state.distScale*(1+Math.sign(e.deltaY)*0.1))),customCamera:null});show();}},{passive:false});
canvas.addEventListener('webglcontextlost',e=>{e.preventDefault();cancelAnimationFrame(nextFrame);element('error').textContent='WebGL context lost. Waiting for restore.';});
canvas.addEventListener('webglcontextrestored',()=>location.reload());
window.VIEWER={
    get gl(){return gl;},
    get canvas(){return canvas;},
    get scene(){return scene;},
    get parameters(){return parameters;},
    get pipelineTargets(){return pipelineTargets;},
    get simStep(){return simStep;},
    get simTime(){return simTime;},
    advanceSimulation,
    stepPipeline,
    resizeGrid,
    resizeOutput,
    reset,
    show,
    drawPass,
    readTarget
};

window.VIEWER_API={
    setPlaying,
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
        show();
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
            frame, time, quality:scene.levels?Number(quality.value):null, dt:lastDt, seed:baseSeed, frameSeed:st?.frameSeed??frameSeedFor(frame),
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
