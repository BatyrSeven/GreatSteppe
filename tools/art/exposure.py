"""Read-only display-space checks for studio PNGs. Darkness alone is not a quality score."""
from argparse import ArgumentParser
from pathlib import Path

import numpy as np
from PIL import Image


def summarize(path):
    with Image.open(path) as source:
        assert source.format == 'PNG' and source.mode in ('RGB', 'RGBA')
        colors = np.asarray(source, dtype='f')[:, :, :3]
    # Approximate sRGB luma code values for display clipping checks only.
    luma = colors[:, :, 0]*.2126 + colors[:, :, 1]*.7152 + colors[:, :, 2]*.0722
    white = np.mean((colors >= 253).all(axis=2))
    black = np.mean((colors <= 2).all(axis=2))
    center = np.median(colors.reshape(-1, 3), axis=0)
    p = np.percentile(luma, (5, 50, 95))
    print(f'{str(path):52} {colors.shape[1]:4}x{colors.shape[0]:4}',
          f'{white*100:7.3f} {black*100:7.3f}',
          np.rint(center).astype(int), np.rint(p).astype(int))
    return white < .008 and black < .008 and p[2]-p[0] > 32


if __name__=='__main__':
    parser = ArgumentParser()
    parser.add_argument('captures', nargs='+', type=Path)
    parser.add_argument('--check', action='store_true', help='Fail on gross clipping or very low contrast')
    args = parser.parse_args()
    print('Studio landscape PNG                    Resolution  White % Black % Median RGB   Luma 5/50/95')
    results = [summarize(p) for p in args.captures]
    if args.check and not all(results):
        raise SystemExit('Review clipped exposures')
