"""Generate original short Foley and restrained environmental effects for SHIFT 03:17."""
import math, random, wave, array
from pathlib import Path
out=Path(__file__).resolve().parents[2]/"game/assets/audio/ambient"
rate=22050
r=random.Random(3017)
for name,length in [("step_snow",.30),("step_lino",.24),("step_wood",.28),("step_metal",.25),("door_latch",.32),("distant_steps",1.9),("presence",1.4)]:
    samples=array.array("h"); lp=0; last=0
    for i in range(int(rate*length)):
        t=i/rate; n=r.uniform(-1,1); lp=lp*.90+n*.10; high=n-last;last=n
        if name=="step_snow":
            env=math.exp(-t*14)*min(t*55,1)
            y=(.42*high+.45*lp+.14*math.sin(2*math.pi*94*t))*env*(.80+.20*math.sin(2*math.pi*27*t))
        elif name.startswith("step"):
            env=math.exp(-t*23)*min(t*160,1)
            mode={"step_lino":105,"step_wood":72,"step_metal":182}[name]
            y=(.32*lp+.41*math.sin(2*math.pi*mode*t)+.18*math.sin(2*math.pi*mode*2.7*t)+.08*high)*env
        elif name=="door_latch":
            env=math.exp(-t*10)*min(t*80,1)
            y=(.48*lp+.2*math.sin(2*math.pi*54*t)+.15*math.sin(2*math.pi*162*t))*env
            k=t-.15
            if k>0:y+=.2*math.exp(-k*40)*math.sin(2*math.pi*460*k)
        elif name=="distant_steps":
            y=0.0
            for stamp in [.12,.66,1.26]:
                k=t-stamp
                if k>0:y+=(.51*lp+.22*math.sin(2*math.pi*68*k))*math.exp(-k*18)*min(k*100,1)
        else:
            env=math.sin(math.pi*t/length)**2
            y=(.28*lp+.09*math.sin(2*math.pi*(43*t+4*t*t))+.05*math.sin(2*math.pi*89*t))*env
        # 12 ms release avoids end clicks; restrained peaks.
        fade=min(1,(length-t)/.012)
        samples.append(int(max(-1,min(1,y*.70*fade))*32767))
    with wave.open(str(out/(name+".wav")),"wb") as w:
        w.setparams((1,2,rate,len(samples),"NONE","not compressed"))
        w.writeframes(samples.tobytes())
