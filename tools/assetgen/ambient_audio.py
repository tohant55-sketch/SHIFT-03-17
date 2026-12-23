"""Generate original seamless mono ambience for SHIFT 03:17."""
import math, random, wave, array
from pathlib import Path
out=Path(__file__).resolve().parents[2]/"game/assets/audio/ambient"
rate=22050; secs=8; count=rate*secs
r=random.Random(317)
for name in ["wind","hum","radio"]:
    # Integer-period oscillators make both ends of each buffer meet.
    samples=array.array("h")
    tones=[]
    if name=="wind":
        tones=[(r.randint(16,820),r.uniform(0,math.tau),1.0/(1+i/16)) for i in range(90)]
    elif name=="radio":
        tones=[(r.randint(1000,18000),r.uniform(0,math.tau),1.0) for i in range(42)]
    else:
        tones=[(400,0,1.0),(800,0,0.28),(1200,0,0.12),(404,1,0.12)]
    scale=0.20/math.sqrt(sum(a*a for _,_,a in tones))
    for j in range(count):
        x=j/count
        env=(0.5+0.22*math.sin(math.tau*x*3)+0.13*math.cos(math.tau*x*5)) if name=="wind" else 0.60
        y=sum(a*math.sin(math.tau*f*x+p) for f,p,a in tones)*scale*env
        samples.append(int(max(-1,min(1,y))*32767))
    with wave.open(str(out/(name+".wav")),"wb") as w:
        w.setparams((1,2,rate,count,"NONE","not compressed"))
        w.writeframes(samples.tobytes())
