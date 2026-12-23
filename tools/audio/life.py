"""The calls, footsteps and distant work of the inhabited valley."""
import sys
sys.dont_write_bytecode=True
import numpy as np

from press import (Bank, RATE, RNG, clock, envelope, source, cut, shape,
                   fit, modes, grain, add)


def hills(a,wet=.22):
    # Two diffuse returns. Reflected consonants and ringing metal lose some top.
    out=np.pad(a,(0,round(RATE*.401)))
    damp=shape(a,177.,3840.)
    for i in range(33):
        delay=.074+RNG.random()**1.36*.277
        add(out,damp,delay,RNG.choice([-1,1])*wet*.31*np.exp(-6.71*delay))
    return out


def scallop(code,start=0.,duration=None,speed=1.,low=162.,high=9695.,fade=.11):
    return envelope(source(code,start,duration,speed,low,high),.008,fade)


def harness(k):
    t=clock(.618)
    y=grain(t,137.,968.,.065,.022,.33)
    a=cut("0619",[2.11,4.485,7.44,8.595,9.515,10.38][k],.446,pre=.068,
          speed=RNG.uniform(.71,.893),low=1180.,high=13890.)
    add(y,a,.044,.751)
    add(y,modes(t,[(586,.81,.021),(1302,.3,.039),(2303,.214,.069)],
                .92+.049*k),.067,.18)
    add(y,grain(t,267.,1215.,.02),.219,.19)
    return y


def hub(k):
    t=clock(1.012)
    y=grain(t,79.,407.,.31,.046,.31)
    for j in range(3):
        at=.028+j*.294+RNG.uniform(.0,.054)
        shell=modes(t,[(87.,.87,.065),(124,.823,.043),(267,.64,.026),(531,.289,.021)],
                    RNG.uniform(.86,1.236))
        add(y,shell,at,.43)
        add(y,shell,at+.044,.196)
        add(y,grain(t,361.,4367.,.048),at,.3)
    # Shift timber and axle separately. Leave a breath of air after each rut.
    rub=cut("2517",[1.705,4.045,5.41,6.46][k],.383,.183,
            RNG.uniform(.318,.462),100.,4176.)
    body=cut("3053",.59,.474,.238,RNG.uniform(.421,.611),67.,3515.)
    add(y,rub,.041+.046*k,.115)
    add(y,body,.358-.061*k,.39)
    return envelope(y,.003,.08)


def pottery(k):
    t=clock(1.945)
    loop=2.*np.pi*t*(.61+.053*k)
    y=grain(t,174.,693.,2.,.318,.61)*(.665+.291*np.sin(loop))
    y+=grain(t,450.,3135.,1.,.533,.123)*(.741+.251*np.cos(loop))
    scuff=fit(scallop("0013",3.13+.9*k,1.38,.79,364.,6474.))
    add(y,scuff,.045,.193)
    for i,(at,level) in enumerate([(.434,.69),(.577,.161),(1.528,.41)]):
        tap=modes(t,[(362,1.,.042),(840,.49,.073),(1493,.28,.068),(2490,.148,.052)],
                  [.91,1.19,1.36][k]*(.94 if i==2 else 1.))
        tap+=grain(t,367.,4257.,.012,.001,.526)
        add(y,tap,at+RNG.uniform(-.03,.03),level)
    return envelope(y,.112,.221)


def flight(k,group):
    # Audible air and wing movement. The birds do not vocalise.
    t=clock(3.162 if group else 2.37)
    y=np.zeros_like(t)
    for j in range(3 if group else 1):
        speed=[.547,.442,.493][k] if group else [.351,.31,.39][k]
        wing=scallop("2891",.14+.119*j,.879 if group else .575,
                      speed*RNG.uniform(.87,1.15),226.,6591.,fade=.209)
        add(y,fit(envelope(wing,.133,.335)),.017+j*.495,[.47,.991,.462][j])
    for j in range(6 if group else 3):
        at=.021+j*(.412 if group else .693)
        air=grain(t,271.,1577.,.129,.084)*.37
        flutter=cut("1633",15.48+k*2.423+j*.69,.456,.142,.875,341.,7731.)
        add(y,air,at,.493)
        add(y,flutter,at+.023,.326)
    return hills(envelope(y,.181,.386),.112)


def market(k):
    t=clock(1.644)
    bell=[(667.,.481,.152),(1443.,.772,.271),(1780.,.385,.258),(3044.,.487,.138),(3971.,.188,.251),(5172.,.319,.088)]
    pitch=[1.02,.901,1.159,1.34][k]
    y=grain(t,248.,1627.,.36,.061,.29)
    for n,(at,level) in enumerate([(.041,.54),(.326,.31),(.99,.185)]):
        ring=modes(t,bell,pitch*([.727,1.16,1.37,.76][k] if n==1 else 1.))
        add(y,ring,at*RNG.uniform(.931,1.174),level)
    add(y,cut("0619",[2.11,4.485,7.44,8.595][k],.251,.035,.871),.266,.74)
    return hills(y,.10)


def make():
    bank=Bank("life")
    for code in ("2343","2345"):
        bank.take("bleat",hills(scallop(code,low=195.,high=5840.),.18))
    for i,at in enumerate((3.2,7.45,28.21)):
        wool=source("2971",at,1.56+i*.29,.883+.027*i,160.,4407.)
        bank.take("flock",hills(envelope(wool,.28,.57)))
    for code in ("1543","0287"):
        bank.take("snort",hills(scallop(code,low=82.,high=10981.,fade=.036),.093))
    for code in ("0863","1542"):
        bank.take("whinny",hills(scallop(code,low=135.,high=6923.),.372))
    for k in range(6): bank.take("bridle",harness(k))
    for k in range(4): bank.take("yoke",hub(k))
    for k in range(4): bank.take("merchant",market(k))
    for k,at in enumerate((13.55,26.2,37.4,42.7)):
        canvas=source("1633",at,1.23+k*.25,.913,109.,4836.)
        bank.take("banner",envelope(canvas,.151,.29))
    for k in range(3): bank.take("wheel",pottery(k))
    for k,at in enumerate((3.53,6.79,8.98)):
        steel=scallop("3589",at,[1.724,1.046,.792][k],.637+.052*k,178.,7014.,fade=.31)
        bank.take("smith",hills(steel,.31))
    for k,(start,length) in enumerate(((0.,2.19),(.202,.815),(.94,1.24))):
        twig=scallop("1667",start,length,.977-.063*k,1582.,8962.)
        bank.take("song",hills(twig,.36))
    for k in range(3): bank.take("cranes",flight(k,True))
    for k in range(3): bank.take("eagle",flight(k,False))
    for k in range(6):
        t=clock(.318)
        y=grain(t,179.,742.,.038,.007,.63)
        add(y,cut("0510",[1.21,2.165,3.075,4.035,5.005,5.84][k],.217,.032,.97,137.,7211.),.002,.56)
        add(y,grain(t,318.,1083.,.049,.021),.064,.315)
        bank.take("sandal",y)
    bank.finish(["tools/audio/life.py","tools/audio/press.py"])


if __name__=="__main__":
    make()
