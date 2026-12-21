"""Rebuild the five original mono PCM cues for the Lantern trial."""
from math import sin,pi,exp,tau
import array,random,wave,pathlib
root = pathlib.Path(__file__).resolve().parents[1]
rng=random.Random(342)
hz=24000
for name,seconds in [('sea',8),('bell',4),('roar',3.6),('foot',.26),('match',1.35)]:
 buf=array.array('h')
 lo=mid=0.
 for i in range(int(seconds*hz)):
  t=i/hz
  noise=rng.uniform(-1,1)
  lo+=.022*(noise-lo)
  mid+=.18*(noise-mid)
  s=t*tau
  if name=='sea':
   v=(mid*.08+lo*.56)*(.76+.2*sin(.25*s)+.12*sin(.625*s))+.021*sin(55*s)+.019*sin(82.5*s+sin(.125*s))+.009*sin(165.25*s)
  elif name=='bell':
   v=sum(a*sin(s*f)*exp(-t*d) for a,f,d in [(.14,94.,.75),(.11,188.2,1.3),(.07,191,1.2),(.06,223.65,1.6),(.052,281,2),(.042,386.48,2.2),(.042,540.1,2.9),(.045,758.2,3.1),(.015,1390,4.5)])+.11*mid*exp(-t*46)
  elif name=='foot':v=(.16*sin(s*(123-88*t))+.32*mid+.085*noise)*exp(-38*t)
  elif name=='match':v=(.19*lo+.14*mid+.025*noise+.08*sin(s*(245+t*51))+.035*sin(s*499.9))*exp(-2.7*t)
  else:
   p=s*(56+16*exp(-t*1.1)-2.8*t)+2.8*sin(s*2.55)
   v=(lo*1.4+mid*.16+.19*sin(p)+.079*sin(p*1.55)+.08*sin(p*2.11))*min(1,t*3)*min(1,(seconds-t)*.54)
  buf.append(int(32767*max(-.93,min(.93,v*min(1,t*170,(seconds-t)*26)))))
 with wave.open(str(root/'assets/SpireFrontier/demo/art/lantern'/(name+'.wav')),'wb') as f:
  f.setparams((1,2,hz,0,'NONE','NONE'))
  f.writeframes(buf.tobytes())
