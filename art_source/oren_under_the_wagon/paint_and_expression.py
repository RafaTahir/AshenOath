"""Oren's black cart paint and the smile Sella gets before he washes.

Input coordinates are the same anatomical donor coordinates used by his porch
and wagon figures. Paint is laid onto the final skin triangles at each pose.
"""
import math
import numpy as np


def _bell(x, center, width):
    return np.exp(-((x - center) / width)**2)


def smile(raw_xyz, young_xyz, amount):
    shaped = np.array(young_xyz, copy=True)
    if not amount:
        return shaped
    x, y, z = np.asarray(raw_xyz).T
    side = np.abs(x)
    front = np.clip((z - .046) / .029, 0., 1.)
    # His left corner yields first. Keep the middle of the mouth together
    # while the corners climb and the lower cheeks gather against the eyes.
    corners = _bell(side, .025, .0125) * _bell(y, 1.6235, .0118)
    cheeks = _bell(side, .041, .021) * _bell(y, 1.654, .019)
    lid = _bell(side, .028, .015) * _bell(y, 1.678, .0071)
    upper_lip = _bell(side, .013, .012) * _bell(y, 1.6285, .0049)
    lower_lip = _bell(x, 0., .026) * _bell(y, 1.6155, .0062)
    weight = amount * front * (.93 + .10 * np.tanh(x / .016))
    shaped[:, 0] += weight * np.tanh(x/.006) * (.00165*corners + .0007*cheeks)
    shaped[:, 1] += weight * (.00435*corners + .00215*cheeks + .00085*lid
                              + .00065*upper_lip + .00035*lower_lip)
    shaped[:, 2] += weight * (-.0024*corners + .0018*cheeks + .00055*lower_lip)
    return shaped


def paint_nose(figure, surface):
    # The base smear crosses the curved side of the nose. Dry breaks leave
    # bare skin between its edge and the two much smaller fingerprints.
    spots = [
        (.0067, 1.6551, .0071, .0032, .59),
        (.0129, 1.6592, .00125, .00065, .72),
        (.0147, 1.6606, .00061, .00038, .37),
        (.0015, 1.6506, .00085, .00050, .40),
    ]
    for spot, (cx, cy, length, width, tilt) in enumerate(spots):
        points, uvs, colors, triangles = [], [], [], []
        middle, normal, _ = surface.chin(cx, cy)
        points.append(middle + normal*.00019)
        uvs.append([.5, .5])
        colors.append([.086, .075, .070])
        steps, rings = (42, 5) if spot == 0 else (18, 2)
        for row in range(1, rings + 1):
            r = row / rings
            for i in range(steps):
                a = math.tau * i / steps
                edge = (1. + .075*math.sin(3*a+spot) + .045*math.cos(7*a + .8)
                        + .032*math.sin(13*a-.16)) if spot == 0 else 1. + .08*math.cos(4*a+spot)
                u, v = r*edge*math.cos(a), r*edge*math.sin(a)
                x = cx + length*u*math.cos(tilt) - width*v*math.sin(tilt)
                y = cy + length*u*math.sin(tilt) + width*v*math.cos(tilt)
                p, n, _ = surface.chin(x, y)
                points.append(p + n*(.00012 + .00009*(1.-r) + .000025*math.sin(7*a)))
                uvs.append([.5 + .46*u, .5 + .46*v])
                drag = (.021*math.cos(20*v + 3*u)**2 + .065*r**3
                        + .009*math.sin(4*a + 8*r)) * (1. if spot == 0 else .65)
                colors.append([.073 + drag, .065 + .79*drag, .061 + .61*drag])
                here = 1 + (row-1)*steps + i
                after = 1 + (row-1)*steps + (i+1) % steps
                if row == 1:
                    triangles.append((0, here, after))
                else:
                    triangles.extend(((here - steps, here, after),
                                      (here - steps, after, after - steps)))
        figure.add("WagonPaint", points, triangles, uvs)
        figure.surfaces["WagonPaint"].setdefault("color", []).extend(np.array(colors).round(5).ravel().tolist())
    center, outer, _ = surface.chin(spots[0][0], spots[0][1])
    return center + outer*.00019, outer
