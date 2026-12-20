"""Verify or regenerate subsetted MaterialSymbolsRounded.ttf from AppSymbols.

The committed MaterialSymbolsRounded.ttf is already axis-pinned (GRAD=0, opsz=24,
wght=100..700, FILL=0..1) and subsetted to the codepoints in
lib/core/theme/app_symbols.dart.

- In CI / default mode (`python tool/optimize_symbol_fonts.py`), verifies exact
  glyph coverage (no missing or extra codepoints) and variable axes.
- After adding new icons to lib/core/theme/app_symbols.dart, regenerate from an
  unsubsetted Material Symbols Rounded variable font (e.g. git show
  626bd879:pulse_flutter/assets/fonts/material_symbols/MaterialSymbolsRounded.ttf
  or upstream MaterialSymbolsRounded[FILL,GRAD,opsz,wght].ttf) via:
    python tool/optimize_symbol_fonts.py --source-font path/to/full.ttf
"""
import argparse
import json
import math
import pathlib
import re
from fontTools.pens.boundsPen import BoundsPen
from fontTools.subset import Options, Subsetter
from fontTools.ttLib import TTFont
from fontTools.varLib.instancer import instantiateVariableFont


def load_app_symbol_codepoints(root):
    source = (root / 'lib/core/theme/app_symbols.dart').read_text(encoding='utf-8')
    codepoints = sorted({
        int(match, 16)
        for match in re.findall(r'IconData\(\s*0x([0-9a-fA-F]+)', source)
    })
    if not codepoints:
        raise ValueError('No IconData codepoints found in app_symbols.dart')
    return codepoints


def bounds(font, glyph, location):
    if font['glyf'][glyph].numberOfContours == 0:
        return None
    glyphs = font.getGlyphSet(location=location)
    pen = BoundsPen(glyphs)
    glyphs[glyph].draw(pen)
    return pen.bounds


def verify_optimized(font, required_codepoints):
    cmap = font.getBestCmap()
    required = set(required_codepoints)
    actual = set(cmap)
    missing = sorted(required - actual)
    if missing:
        hex_list = ', '.join(hex(cp) for cp in missing)
        raise ValueError(f'Missing AppSymbols codepoints in font: {hex_list}')
    extra = sorted(actual - required)
    if extra:
        hex_list = ', '.join(hex(cp) for cp in extra)
        raise ValueError(f'Extra unused codepoints in subsetted font: {hex_list}')
    axes = {axis.axisTag: axis for axis in font['fvar'].axes}
    if set(axes) != {'wght', 'FILL'}:
        raise ValueError(f'Unexpected remaining axes: {set(axes)}')
    if axes['wght'].minValue != 100 or axes['wght'].maxValue != 700:
        raise ValueError('Supported weights changed')
    if axes['FILL'].minValue != 0 or axes['FILL'].maxValue != 1:
        raise ValueError('Supported FILL range changed')
    return cmap


def optimize(source, destination, required_codepoints):
    original = TTFont(source, recalcTimestamp=False)
    result = None
    temporary = destination.with_suffix('.ttf.tmp')
    try:
        axis_tags = {axis.axisTag for axis in original['fvar'].axes}
        if not {'GRAD', 'opsz'} <= axis_tags:
            cmap = verify_optimized(original, required_codepoints)
            before_size = source.stat().st_size
            original.close()
            original = None
            if destination != source:
                destination.parent.mkdir(parents=True, exist_ok=True)
                destination.write_bytes(source.read_bytes())
            return {
                'font': destination.name,
                'status': 'verified_existing',
                'before': before_size,
                'after': destination.stat().st_size,
                'unicode_codepoints': len(cmap),
                'outline_checks': 0,
            }

        orig_cmap = original.getBestCmap()
        missing = sorted(set(required_codepoints) - set(orig_cmap))
        if missing:
            raise ValueError(
                f'Source font missing codepoints: {[hex(c) for c in missing]}'
            )

        result = instantiateVariableFont(
            original,
            {'GRAD': 0, 'opsz': 24, 'wght': (100, 400, 700)},
            inplace=False,
            optimize=True,
        )
        opts = Options(
            layout_features=['*'],
            name_IDs=['*'],
            name_legacy=True,
            name_languages=['*'],
            drop_tables=[],
        )
        subsetter = Subsetter(options=opts)
        subsetter.populate(unicodes=required_codepoints)
        subsetter.subset(result)

        new_cmap = verify_optimized(result, required_codepoints)
        checks = 0
        for weight in (100, 400, 700):
            for fill in (0, 1):
                for cp in required_codepoints:
                    before = bounds(
                        original,
                        orig_cmap[cp],
                        {'GRAD': 0, 'opsz': 24, 'wght': weight, 'FILL': fill},
                    )
                    after = bounds(
                        result,
                        new_cmap[cp],
                        {'wght': weight, 'FILL': fill},
                    )
                    checks += 1
                    if before is None or after is None:
                        if before != after:
                            raise ValueError(f'Empty glyph changed for {hex(cp)}')
                    elif not all(
                        math.isclose(a, b, abs_tol=1.0)
                        for a, b in zip(before, after)
                    ):
                        raise ValueError(f'Glyph bounds changed for {hex(cp)}')

        destination.parent.mkdir(parents=True, exist_ok=True)
        result.save(temporary)
        before_size = source.stat().st_size
        after_size = temporary.stat().st_size
        original.close()
        original = None
        result.close()
        result = None
        if after_size >= before_size:
            raise ValueError('Font optimization increased size')
        temporary.replace(destination)
        with TTFont(destination) as verified:
            verify_optimized(verified, required_codepoints)
        return {
            'font': destination.name,
            'status': 'optimized_and_subsetted',
            'before': before_size,
            'after': after_size,
            'unicode_codepoints': len(new_cmap),
            'outline_checks': checks,
        }
    finally:
        if original is not None:
            original.close()
        if result is not None:
            result.close()
        if temporary.exists():
            temporary.unlink()


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--output-dir', type=pathlib.Path)
    parser.add_argument('--source-font', type=pathlib.Path)
    args = parser.parse_args()
    root = pathlib.Path(__file__).resolve().parents[1]
    folder = root / 'assets/fonts/material_symbols'
    required_codepoints = load_app_symbol_codepoints(root)
    fonts = sorted(folder.glob('MaterialSymbols*.ttf'))
    if [f.name for f in fonts] != ['MaterialSymbolsRounded.ttf']:
        raise ValueError(
            f'Expected only MaterialSymbolsRounded.ttf, found {[f.name for f in fonts]}'
        )
    source = args.source_font or fonts[0]
    destination = (args.output_dir or folder) / 'MaterialSymbolsRounded.ttf'
    report = optimize(source, destination, required_codepoints)
    print(json.dumps([report], indent=2))


if __name__ == '__main__':
    main()
