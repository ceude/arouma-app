"""Writes the list of Skia files we compile (CPU raster + path operations only: no GPU, no codecs, no system fonts).
usage: skia_sources.py <skia checkout> <out.cmake>"""
import re, sys, os
root, out = sys.argv[1], sys.argv[2]
def lists(f):
    t = open(os.path.join(root, 'gn', f)).read(); d = {}
    for name, op, body in re.findall(r'^(skia_\w+)\s*(\+?=)\s*\[(.*?)\]', t, re.S | re.M):
        d.setdefault(name, []).extend(x.replace('$_src', 'src').replace('$_include', 'include').replace('$_modules', 'modules') for x in re.findall(r'"([^"]+)"', body))
    return d
D = {}
for f in ('core.gni', 'pathops.gni', 'effects.gni', 'utils.gni', 'sksl.gni', 'ports.gni'): D.update(lists(f))
want = ['skia_core_sources', 'skia_pathops_sources', 'skia_effects_sources', 'skia_colorfilters_sources', 'skia_ports_sources', 'skia_sksl_core_sources', 'skia_sksl_core_module_sources', 'skia_sksl_pipeline_sources', 'skia_no_encode_jpeg_srcs', 'skia_no_encode_png_srcs', 'skia_no_encode_webp_srcs', 'skia_utils_private']
S = [x for w in want for x in D.get(w, []) if x.endswith('.cpp')]
S = [x for x in S if 'SkGlobalInitialization' not in x]
S += ['src/ports/SkLog_stdio.cpp', 'src/ports/SkMemory_malloc.cpp', 'src/ports/SkOSFile_posix.cpp', 'src/ports/SkDiscardableMemory_none.cpp', 'modules/skcms/skcms.cc', 'modules/skcms/src/skcms_TransformBaseline.cc']
seen, L = set(), []
for x in S:
    if x not in seen and os.path.exists(os.path.join(root, x)): seen.add(x); L.append(x)
open(out, 'w').write('set(SKIA_SRC\n' + '\n'.join('  ${SKIA_DIR}/' + x for x in L) + ')\n'); print(len(L), 'files;', {w: len(D.get(w, [])) for w in want})
