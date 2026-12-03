"""A small, closed-mouth rumble for the Hearthscale settling against Kael."""
import numpy as np


RATE = 22050


def sound():
    t = np.arange(round(RATE * 1.74)) / RATE
    # Two breaths share the same faintly uneven throat rhythm. Keep the upper
    # harmonics audible at low volume on a small speaker without a sharp attack.
    breath = np.interp(t, [0., .16, .40, .68, .80, .98, 1.24, 1.54, 1.74],
                       [0., .55, .97, .53, .09, .45, .76, .33, 0.])
    pulse = 32.2 + 4.3*breath + .72*np.sin(2*np.pi*1.7*t)
    phase = 2*np.pi*np.cumsum(pulse)/RATE
    voice = np.zeros_like(t)
    for k, weight in enumerate([.17,.49,.53,.31,.21,.12,.068,.036,.019], 1):
        color = 1. + .08*np.cos(k*.8 + 2*np.pi*t/1.7)
        voice += weight*color*np.sin(k*phase + .23*k)
    grain = np.random.default_rng(1644).normal(0., 1., size=len(t))
    soft_air = np.convolve(grain, np.hanning(31)/15., mode="same")
    sample = (voice + .070*soft_air)*(breath*breath*(3.-2.*breath))
    return np.asarray(sample*(23500./max(abs(sample))), dtype="<i2").tobytes()
