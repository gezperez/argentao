#!/usr/bin/env python3
"""Move functions out of sim/world.gd into a static module (docs/SPLIT.md 1.1).
usage: split_move.py MODULE_FILE ClassName "description" func1,func2,...
Environment: SRC (default sim/world.gd), RECV (the receiver's name in the new
file: w for the world, m for the main scene), EXTRA (comma list of the source
class's inherited members, such as get_viewport or size, to prefix too).
"""
import re, sys, subprocess, os
root = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..')
os.chdir(root)
mod_file, cls, desc, names = sys.argv[1], sys.argv[2], sys.argv[3], sys.argv[4].split(',')
src = os.environ.get('SRC', 'sim/world.gd')
RECV = os.environ.get('RECV', 'w')
EXTRA = [x for x in os.environ.get('EXTRA', '').split(',') if x]
text = open(src).read()
lines = text.split('\n')

# top-level members of the world
members_var = set(EXTRA); members_func = set(); preloads = {}; used_preloads = set()
for l in lines:
    m = re.match(r'^(?:@onready\s+)?var\s+([A-Za-z_]\w*)', l)
    if m: members_var.add(m.group(1))
    m = re.match(r'^const\s+([A-Za-z_]\w*)\s*=\s*preload\((.*)\)', l)
    if m:
        preloads[m.group(1)] = l
        continue
    m = re.match(r'^const\s+([A-Za-z_]\w*)', l)
    if m: members_var.add(m.group(1))
    m = re.match(r'^(?:static\s+)?func\s+([A-Za-z_]\w*)', l)
    if m: members_func.add(m.group(1))
    m = re.match(r'^enum\s+([A-Za-z_]\w*)', l)
    if m: members_var.add(m.group(1))

# find each function's span: from preceding doc comments through body end
def find_func(name):
    for i, l in enumerate(lines):
        if re.match(r'^(?:static\s+)?func\s+%s\s*\(' % re.escape(name), l):
            start = i
            while start > 0 and lines[start-1].startswith('##'):
                start -= 1
            end = i + 1
            while end < len(lines):
                ln = lines[end]
                if ln == '' or ln.startswith('\t') or ln.startswith(' ') :
                    end += 1
                    continue
                break
            # trim trailing blank lines
            while end > i + 1 and lines[end-1].strip() == '':
                end -= 1
            return start, i, end
    raise SystemExit('function not found: ' + name)

spans = {n: find_func(n) for n in names}
is_static = {n: lines[spans[n][1]].startswith('static func') for n in names}
moved = set(names)
moved_static = {n for n in names if is_static[n]}
# static funcs already in world? note
# Rewriting
IDENT = re.compile(r'[A-Za-z_]\w*')

def split_code(line):
    """Yield (is_code, text) pieces: code outside strings and comments."""
    out = []; i = 0; n = len(line); buf = ''
    while i < n:
        c = line[i]
        if c == '#':
            out.append((True, buf)); out.append((False, line[i:])); return out
        if c in '"\'':
            q = c
            j = i + 1
            while j < n and line[j] != q:
                if line[j] == '\\': j += 1
                j += 1
            out.append((True, buf)); buf = ''
            out.append((False, line[i:j+1]))
            i = j + 1
            continue
        buf += c; i += 1
    out.append((True, buf))
    return out

def locals_of(sig, body_lines):
    loc = set()
    m = re.search(r'\((.*)\)', sig)
    if m:
        for p in re.split(r',\s*(?![^()]*\))', m.group(1)):
            pm = re.match(r'\s*([A-Za-z_]\w*)', p)
            if pm: loc.add(pm.group(1))
    for l in body_lines:
        for mm in re.finditer(r'\bvar\s+([A-Za-z_]\w*)', l): loc.add(mm.group(1))
        for mm in re.finditer(r'\bfor\s+([A-Za-z_]\w*)\s+in\b', l): loc.add(mm.group(1))
        for mm in re.finditer(r'\bfor\s+([A-Za-z_]\w*)\s*,\s*([A-Za-z_]\w*)\s+in\b', l):
            loc.add(mm.group(1)); loc.add(mm.group(2))
        for mm in re.finditer(r'\bmatch\b.*', l): pass
        for mm in re.finditer(r'\bfunc\s*\(([^)]*)\)', l):
            for p in mm.group(1).split(','):
                pm = re.match(r'\s*([A-Za-z_]\w*)', p)
                if pm: loc.add(pm.group(1))
    return loc

KEYW = set('if elif else for while match return break continue pass var const func static in and or not is as true false null self await signal class extends preload'.split())
warnings = []

static_refs = {}
cur_static = [None]
def rewrite_line(line, loc, fname):
    pieces = split_code(line)
    res = ''
    for is_code, txt in pieces:
        if not is_code:
            res += txt; continue
        out = ''; pos = 0
        for m in IDENT.finditer(txt):
            s, e = m.span(); name = m.group(0)
            prev = txt[:s].rstrip()
            after = txt[e:]
            out += txt[pos:s]; pos = e
            preceded_by_dot = prev.endswith('.') and not prev.endswith('..')
            if name == 'self':
                out += RECV; continue
            if preceded_by_dot or name in KEYW:
                out += name; continue
            # dictionary key like {name: ...}? identifiers followed by ':' inside braces are rare; skip detection
            if name in loc:
                out += name; continue
            if name in preloads:
                used_preloads.add(name); out += name; continue
            nxt = after.lstrip()[:1]
            if name in moved_static and nxt == '(':
                out += name; continue
            if name in moved and nxt == '(':
                # call to a moved function: pass w first
                inner = after.lstrip()[1:2]
                out += name
                # insert w after the paren later: mark
                out += '\x00'
                continue
            if cur_static[0] and (name in members_func or name in members_var) and name not in moved_static:
                static_refs.setdefault(cur_static[0], set()).add(name)
            if name in members_func and nxt == '(':
                out += RECV + '.' + name; continue
            if name in members_func and name not in loc:
                # bare reference to a function (Callable)
                out += RECV + '.' + name; warnings.append((fname, 'bare callable ' + name)); continue
            if name in members_var:
                # constants used by the moved group only are handled by caller; default: w.NAME
                out += RECV + '.' + name; continue
            out += name
        out += txt[pos:]
        # insert w after marked paren
        def ins(mm):
            return mm.group(1) + '(' + RECV + ', ' if mm.group(2) != ')' else mm.group(1) + '(w'
        out = re.sub(r'(\w+)\x00\s*\((\s*\)?)', lambda mm: mm.group(1) + '(' + RECV + '' + (')' if ')' in mm.group(2) else ', ' + mm.group(2).strip()), out)
        res += out
    return res

new_funcs = []
forward_text = {}
for n in names:
    start, i, end = spans[n]
    sig = lines[i]
    body = lines[i+1:end]
    loc = locals_of(sig, body)
    # signature
    cur_static[0] = n if is_static[n] else None
    sm = re.match(r'^(?:static\s+)?func\s+(\w+)\s*\((.*)\)\s*(->\s*[^:]+)?:\s*$', sig)
    if not sm: raise SystemExit('cannot parse signature: ' + sig)
    params = sm.group(2).strip(); ret = sm.group(3) or ''
    if is_static[n]:
        newsig = 'static func %s(%s)%s:' % (n, params, (' ' + ret.strip()) if ret else '')
    else:
        newsig = 'static func %s(%s%s)%s:' % (n, RECV, (', ' + params) if params else '', (' ' + ret.strip()) if ret else '')
    out = [l for l in lines[start:i]]
    out.append(newsig)
    for l in body:
        out.append(rewrite_line(l, loc, n))
    new_funcs.append('\n'.join(out))
    # forward text
    def top_split(t):
        out=[];d=0;cur=''
        for ch in t:
            if ch in '([{': d+=1
            if ch in ')]}': d-=1
            if ch==',' and d==0:
                out.append(cur); cur=''
            else: cur+=ch
        if cur.strip(): out.append(cur)
        return out
    plist = [p.strip().split(':')[0].split('=')[0].strip() for p in top_split(params)] if params else []
    # careful: default values with commas not handled
    callargs = ', '.join(([] if is_static[n] else ['self']) + plist)
    doc = '\n'.join(lines[start:i])
    fw = (doc + '\n' if doc else '') + ('static ' if is_static[n] else '') + 'func %s(%s)%s:\n\t%s%s.%s(%s)' % (n, params, (' ' + ret.strip()) if ret else '', 'return ' if ((ret and 'void' not in ret) or (not ret and any(re.match(r'\s+return \S', b) for b in body))) else '', cls, n, callargs)
    forward_text[n] = fw

bad = {k: v for k, v in static_refs.items() if v}
if bad:
    print('STATIC FUNCTIONS REFER TO WORLD MEMBERS (nothing written):')
    for k, v in bad.items(): print(' ', k, sorted(v))
    sys.exit(2)

# callers outside the group
def outside_callers(n):
    res = subprocess.run(['grep', '-rnw', n, 'sim', 'view', 'tools', 'tests'], capture_output=True, text=True).stdout.splitlines()
    outs = []
    for r in res:
        f, ln, rest = r.split(':', 2)
        ln = int(ln)
        if f == src:
            # inside a moved span?
            inside = any(sp[0] + 1 <= ln <= sp[2] for sp in spans.values())
            if inside: continue
        if f == mod_file: continue
        if re.match(r'^\s*#', rest): continue
        outs.append(r)
    return outs

keep = []
report = []
for n in names:
    oc = outside_callers(n)
    # exclude the definition itself
    oc = [o for o in oc if not re.search(r'func\s+%s\s*\(' % re.escape(n), o)]
    report.append((n, len(oc)))
    if oc or '--keep-all-forwards' in sys.argv: keep.append(n)

# build module
pl = '\n'.join(preloads[n] for n in sorted(used_preloads)) + '\n' if used_preloads else ''
header = 'extends RefCounted\n## %s\n## Moved out of %s (docs/SPLIT.md); no rule changed. Static functions: `%s` is\n## %s.\n\n%s' % (desc, src, RECV, 'the world' if RECV == 'w' else 'the main scene', pl)
mod = header + '\n\n' + '\n\n\n'.join(new_funcs) + '\n'
open(mod_file, 'w').write(mod)

# rewrite world: delete spans (from the end), insert forwards at the first span's place
order = sorted(names, key=lambda n: spans[n][0])
newlines = list(lines)
for n in reversed(order):
    start, i, end = spans[n]
    repl = [forward_text[n]] if n in keep else []
    # also remove a following blank line pair to keep spacing
    newlines[start:end] = repl
out = '\n'.join(newlines)
out = re.sub(r'\n{4,}', '\n\n\n', out)
open(src, 'w').write(out)
print('moved', len(names), 'functions; forwards kept for', len(keep))
for n, c in report: print(' ', n, c, 'outside callers')
for w_ in warnings: print('WARN', w_)
