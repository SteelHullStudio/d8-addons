#!/usr/bin/env python3
"""Static check of Day8 Lua resources against api/day8-api.json.

usage: d8check.py <spec.json> <stable-spec.json> <resources dir> [<other resources dirs>...] [--only res1,res2]
Reports per resource and side: natives that do not exist (called or feature-detected), natives on the wrong side,
planned natives, natives newer than the stable spec used without detection, argument counts outside the spec,
core events on the wrong side, net events nobody registers, exports that do not exist on that side, key mappings
without a command or on a key Day8 reserves, NUI callbacks the page posts to that Lua does not register.
Lines ending in "(info)" are hints, not faults. tools/api-check/README.md explains the run for a release.
"""
import json, os, re, sys, glob

# RegisterKeyMapping refuses these (Day8Core ClientApi.ReservedKeys, the same in 0.7.214 and main)
RESERVED_KEYS = {'F1', 'F8', 'ESCAPE', 'ESC'}
LUA_KEYWORDS = {'and', 'break', 'do', 'else', 'elseif', 'end', 'false', 'for', 'function', 'goto', 'if', 'in', 'local',
                'nil', 'not', 'or', 'repeat', 'return', 'then', 'true', 'until', 'while'}
LUA_STD = {'print', 'pairs', 'ipairs', 'type', 'tostring', 'tonumber', 'pcall', 'xpcall', 'error', 'select', 'rawget',
           'rawset', 'rawequal', 'rawlen', 'setmetatable', 'getmetatable', 'next', 'unpack', 'assert', 'load', 'loadstring',
           'math', 'string', 'table', 'os', 'coroutine', 'utf8', 'bit32', 'collectgarbage', 'require', 'dofile',
           'loadfile', 'json', '_G', '_VERSION', 'debug', 'io', 'setfenv', 'getfenv'}
# manifest directives (resource.lua)
MANIFEST = {'name', 'version', 'author', 'description', 'min_core_version', 'game_version', 'config', 'ui_page',
            'client_scripts', 'server_scripts', 'shared_scripts', 'client_script', 'server_script', 'shared_script',
            'files', 'file', 'content_scripts', 'dependencies', 'dependency', 'fx_version', 'lua54', 'loadscreen'}


def tokenize(src):
    toks = []
    i, n, line = 0, len(src), 1
    while i < n:
        c = src[i]
        if c == '\n':
            line += 1; i += 1; continue
        if c in ' \t\r':
            i += 1; continue
        if src.startswith('--', i):
            m = re.match(r'--\[(=*)\[', src[i:])
            if m:
                close = ']' + m.group(1) + ']'
                j = src.find(close, i + len(m.group(0)))
                j = n if j < 0 else j + len(close)
                line += src.count('\n', i, j); i = j; continue
            j = src.find('\n', i)
            i = n if j < 0 else j
            continue
        m = re.match(r'\[(=*)\[', src[i:])
        if m:
            close = ']' + m.group(1) + ']'
            j = src.find(close, i + len(m.group(0)))
            j = n if j < 0 else j + len(close)
            toks.append(('str', src[i + len(m.group(0)):j - len(close)], line))
            line += src.count('\n', i, j); i = j; continue
        if c in '"\'':
            j, buf = i + 1, []
            while j < n and src[j] != c:
                if src[j] == '\\' and j + 1 < n:
                    buf.append(src[j:j + 2]); j += 2; continue
                if src[j] == '\n': line += 1
                buf.append(src[j]); j += 1
            toks.append(('str', ''.join(buf), line)); i = j + 1; continue
        m = re.match(r'0[xX][0-9a-fA-F]+|\d+\.?\d*(?:[eE][+-]?\d+)?|\.\d+(?:[eE][+-]?\d+)?', src[i:])
        if m and (c.isdigit() or (c == '.' and i + 1 < n and src[i + 1].isdigit())):
            toks.append(('num', m.group(0), line)); i += len(m.group(0)); continue
        m = re.match(r'[A-Za-z_][A-Za-z0-9_]*', src[i:])
        if m:
            w = m.group(0)
            toks.append(('kw' if w in LUA_KEYWORDS else 'name', w, line)); i += len(w); continue
        for p in ('...', '..', '==', '~=', '<=', '>=', '::', '//', '<<', '>>'):
            if src.startswith(p, i):
                toks.append(('op', p, line)); i += len(p); break
        else:
            toks.append(('op', c, line)); i += 1
    return toks


def skip_function(toks, j):
    """toks[j] is the keyword 'function': index after its matching 'end'."""
    depth, skip_then = 0, False
    while j < len(toks):
        t = toks[j]
        if t[0] == 'kw':
            if t[1] in ('function', 'do', 'repeat'):
                depth += 1
            elif t[1] == 'elseif':
                skip_then = True
            elif t[1] == 'then':
                if skip_then: skip_then = False
                else: depth += 1
            elif t[1] in ('end', 'until'):
                depth -= 1
                if depth == 0: return j + 1
        j += 1
    return j


def call_args(toks, k):
    """toks[k] is '(' : returns (list of arg token-slices, index after ')')."""
    depth, j, args, cur = 0, k, [], []
    while j < len(toks):
        t = toks[j]
        if t[0] == 'kw' and t[1] == 'function' and depth >= 1:
            cur.append(('fn', 'function', t[2]))
            j = skip_function(toks, j)
            continue
        if t[1] in ('(', '{', '[') and t[0] == 'op':
            depth += 1
            if depth > 1: cur.append(t)
        elif t[1] in (')', '}', ']') and t[0] == 'op':
            depth -= 1
            if depth == 0:
                if cur: args.append(cur)
                return args, j + 1
            cur.append(t)
        elif t[1] == ',' and t[0] == 'op' and depth == 1:
            args.append(cur); cur = []
        else:
            cur.append(t)
        j += 1
    return args, j


# Day8Core before this read "local x" without a value inside a "for ... in" loop as the list being walked (a second
# name as the key), not as nil. 0.7.229 puts "= nil" behind every such local when it loads a script.
LOOP_LOCAL_FIXED = (0, 7, 229)


def version(v):
    """'0.7.214' -> (0, 7, 214); None for anything that is not a version."""
    m = re.match(r'^\s*v?(\d+)\.(\d+)\.(\d+)', v or '')
    return tuple(int(x) for x in m.groups()) if m else None


def loop_locals(toks):
    """(line, names) of every local without a value inside a for ... in loop, not counting functions defined in it."""
    found, stack, pending = [], [], []
    for k, t in enumerate(toks):
        if t[0] != 'kw': continue
        w = t[1]
        if w == 'function':
            stack.append('fn')
        elif w == 'for':
            j = k + 1
            while j + 1 < len(toks) and toks[j][0] == 'name' and toks[j + 1][1] == ',': j += 2
            pending.append('forin' if j + 1 < len(toks) and toks[j + 1][1] == 'in' else 'for')
        elif w == 'while':
            pending.append('while')
        elif w == 'do':
            stack.append(pending.pop() if pending else 'do')
        elif w in ('if', 'repeat'):
            stack.append(w)
        elif w in ('end', 'until'):
            if stack: stack.pop()
        elif w == 'local' and k + 1 < len(toks) and toks[k + 1][0] == 'name':
            names, j = [], k + 1
            while j < len(toks) and toks[j][0] == 'name':
                names.append(toks[j][1])
                if j + 1 < len(toks) and toks[j + 1][1] == ',': j += 2
                else: break
            if j + 1 < len(toks) and toks[j + 1][1] == '=': continue
            for kind in reversed(stack):
                if kind == 'fn': break
                if kind == 'forin':
                    found.append((t[2], names)); break
    return found


def manifest(resdir):
    path = os.path.join(resdir, 'resource.lua')
    if not os.path.exists(path):
        path = os.path.join(resdir, 'fxmanifest.lua')
    src = open(path, encoding='utf-8', errors='replace').read()
    toks = tokenize(src)
    out = {'client': [], 'server': [], 'shared': [], 'meta': {}, 'ui_page': None, 'files': []}
    i = 0
    while i < len(toks):
        t = toks[i]
        if t[0] == 'name' and t[1] in MANIFEST:
            key = t[1]
            vals = []
            if i + 1 < len(toks) and toks[i + 1][0] == 'str':
                vals = [toks[i + 1][1]]; i += 2
            elif i + 1 < len(toks) and toks[i + 1][1] == '{':
                j = i + 2
                while j < len(toks) and toks[j][1] != '}':
                    if toks[j][0] == 'str': vals.append(toks[j][1])
                    j += 1
                i = j + 1
            else:
                i += 1
            for side in ('client', 'server', 'shared'):
                if key.startswith(side + '_script'):
                    out[side] += vals
            if key == 'ui_page' and vals: out['ui_page'] = vals[0]
            if key in ('files', 'file'): out['files'] += vals
            if key in ('version', 'min_core_version', 'name') and vals: out['meta'][key] = vals[0]
            continue
        i += 1
    files = {'client': [], 'server': []}
    for side in ('client', 'server', 'shared'):
        for pat in out[side]:
            for f in sorted(glob.glob(os.path.join(glob.escape(resdir), pat))):
                if side == 'shared':
                    files['client'].append(f); files['server'].append(f)
                else:
                    files[side].append(f)
    out['bySide'] = files
    return out


class Spec:
    def __init__(self, path, stable):
        d = json.load(open(path))
        s = json.load(open(stable))
        self.fn = {f['name']: f for f in d['functions']}
        self.stable = {f['name'] for f in s['functions']}
        self.stable_version = s.get('version')
        # an event can fire on both sides under one name (voiceTalking, interactionPressed): keep every side
        self.events = {}
        for e in d['events']:
            self.events.setdefault(e['name'], set()).update({'client', 'server'} if e['side'] == 'shared' else {e['side']})

    def sides(self, name):
        f = self.fn.get(name)
        if not f: return set()
        return {'client', 'server'} if f['side'] == 'shared' else {f['side']}

    def arity(self, name):
        f = self.fn[name]
        req, mx = 0, 0
        for p in f.get('params', []):
            if p.get('name', '').startswith('...') or 'plain values' in p.get('type', ''):
                mx = 99; continue
            mx += 1
            t = p.get('type', '')
            # optional: a flag, a type ending in '?', a name ending in '?' (as in "place?"), or "Optional ..." text
            if not (p.get('optional') or t.endswith('?') or p.get('name', '').endswith('?')
                    or 'Optional' in (p.get('description') or '')[:9]):
                req = mx
        return req, mx


def lua_files_info(path):
    src = open(path, encoding='utf-8', errors='replace').read()
    return src, tokenize(src)


def analyse_file(path, toks):
    """Calls, detections, definitions, events and exports in one file."""
    info = {'calls': [], 'detect': [], 'globaldefs': set(), 'locals': set(), 'events': [], 'exportsDef': [],
            'exportsUse': [], 'keymaps': [], 'commands': [], 'nuicb': [], 'refs': []}
    aliases = {}  # local name -> resource of exports['res']
    brace = 0
    for k, t in enumerate(toks):
        prev = toks[k - 1] if k > 0 else ('', '', 0)
        nxt = toks[k + 1] if k + 1 < len(toks) else ('', '', 0)
        if t[0] == 'op' and t[1] == '{': brace += 1
        if t[0] == 'op' and t[1] == '}': brace -= 1
        # locals and params
        if t[0] == 'kw' and t[1] == 'local':
            j = k + 1
            if j < len(toks) and toks[j][1] == 'function':
                info['locals'].add(toks[j + 1][1])
            else:
                names = []
                while j < len(toks) and toks[j][0] == 'name':
                    info['locals'].add(toks[j][1]); names.append(toks[j][1])
                    if j + 1 < len(toks) and toks[j + 1][1] == ',': j += 2
                    else: break
                # local X = exports['res']  /  local A, B = exports['a'], exports['b']  (each name its own value)
                if j + 1 < len(toks) and toks[j + 1][1] == '=':
                    v = j + 2
                    for nm in names:
                        if v + 2 < len(toks) and toks[v][1] == 'exports' and toks[v + 1][1] == '[' and toks[v + 2][0] == 'str':
                            aliases[nm] = toks[v + 2][1]
                            v += 4  # exports [ 'res' ]
                        else:
                            break
                        if v < len(toks) and toks[v][1] == ',': v += 1
                        else: break
        if t[0] == 'kw' and t[1] == 'function':
            # parameters
            j = k + 1
            while j < len(toks) and toks[j][1] != '(':
                j += 1
            j += 1
            while j < len(toks) and toks[j][1] != ')':
                if toks[j][0] == 'name': info['locals'].add(toks[j][1])
                j += 1
            # global function definition: function Name( / function Name.x(
            if nxt[0] == 'name' and prev[1] != 'local':
                after = toks[k + 2] if k + 2 < len(toks) else ('', '', 0)
                if after[1] == '(':
                    info['globaldefs'].add(nxt[1])
                else:
                    info['globaldefs'].add(nxt[1])  # table member: the table is a global
        if t[0] == 'kw' and t[1] == 'for':
            j = k + 1
            while j < len(toks) and toks[j][0] == 'name':
                info['locals'].add(toks[j][1])
                if toks[j + 1][1] == ',': j += 2
                else: break
        # global assignment: Name = ...   (statement level, not a table key, not a.b = )
        if t[0] == 'name' and nxt[1] == '=' and prev[1] not in ('.', ':', 'local', ',') and brace == 0:
            info['globaldefs'].add(t[1])
        # local X = rawget(_G, 'Name')  (an alias called later as X(...) or pcall(X, ...))
        if t[0] == 'kw' and t[1] == 'local' and k + 7 < len(toks) and toks[k + 1][0] == 'name' and toks[k + 2][1] == '=' \
                and toks[k + 3][1] == 'rawget' and toks[k + 4][1] == '(' and toks[k + 5][1] == '_G' and toks[k + 6][1] == ',' and toks[k + 7][0] == 'str':
            info.setdefault('aliasDecl', []).append((k, toks[k + 1][1], toks[k + 7][1]))
        # rawget(_G, 'Name')
        if t[1] == 'rawget' and nxt[1] == '(' and k + 4 < len(toks) and toks[k + 2][1] == '_G' and toks[k + 3][1] == ',' and toks[k + 4][0] == 'str':
            info['detect'].append((toks[k + 4][1], t[2]))
        # _G.Name / _G['Name']
        if t[1] == '_G' and nxt[1] == '.' and k + 2 < len(toks) and toks[k + 2][0] == 'name':
            info['detect'].append((toks[k + 2][1], t[2]))
        if t[1] == '_G' and nxt[1] == '[' and k + 2 < len(toks) and toks[k + 2][0] == 'str':
            info['detect'].append((toks[k + 2][1], t[2]))
        # exports: exports['res']:Fn( / exports['res'].Fn( / alias:Fn(
        if t[1] == 'exports' and nxt[1] == '[' and k + 4 < len(toks) and toks[k + 2][0] == 'str' and toks[k + 3][1] == ']' and toks[k + 4][1] in (':', '.') and k + 5 < len(toks) and toks[k + 5][0] == 'name':
            info['exportsUse'].append((toks[k + 2][1], toks[k + 5][1], t[2]))
        if t[0] == 'name' and t[1] in aliases and nxt[1] in (':', '.') and k + 2 < len(toks) and toks[k + 2][0] == 'name' and k + 3 < len(toks) and toks[k + 3][1] == '(':
            info['exportsUse'].append((aliases[t[1]], toks[k + 2][1], t[2]))
        # calls
        if t[0] == 'name' and (nxt[1] == '(' or nxt[0] == 'str' or nxt[1] == '{') and prev[1] not in ('.', ':', 'function'):
            if nxt[1] == '(':
                args, _ = call_args(toks, k + 1)
            else:
                args = [[nxt]]
            info['calls'].append((t[1], len(args), args, t[2]))
            info.setdefault('callAt', []).append((k, t[1], args, t[2]))
            first = args[0] if args else []
            firstStr = first[0][1] if len(first) == 1 and first[0][0] == 'str' else None
            if t[1] in ('AddEventHandler', 'RegisterNetEvent', 'TriggerEvent', 'TriggerServerEvent', 'TriggerClientEvent',
                        'TriggerLatentClientEvent', 'TriggerLatentServerEvent') and firstStr is not None:
                info['events'].append((t[1], firstStr, t[2], len(args)))
            if t[1] == 'exports' and firstStr is not None and nxt[1] == '(':
                info['exportsDef'].append((firstStr, t[2]))
            if t[1] == 'RegisterKeyMapping' and firstStr is not None:
                info['keymaps'].append((firstStr, t[2]))
                # the key (4th argument): a literal, or Config.X / Config.A.B (looked up in the config file later)
                key = args[3] if len(args) > 3 else []
                if len(key) == 1 and key[0][0] == 'str':
                    info.setdefault('keymapKeys', []).append((firstStr, 'str', key[0][1], t[2]))
                elif len(key) >= 3 and key[0][1] == 'Config' and key[-1][0] == 'name':
                    info.setdefault('keymapKeys', []).append((firstStr, 'config', key[-1][1], t[2]))
            if t[1] == 'RegisterCommand' and firstStr is not None:
                info['commands'].append((firstStr, t[2]))
            if t[1] == 'RegisterNUICallback' and firstStr is not None:
                info['nuicb'].append((firstStr, t[2]))
        # bare references to PascalCase globals (feature detection like `if GetBlockBounds then`)
        if t[0] == 'name' and t[1][:1].isupper() and nxt[1] not in ('(', '=', '.', ':', '[') and prev[1] not in ('.', ':', 'function', 'local'):
            info['refs'].append((t[1], t[2]))
    info['loopLocals'] = loop_locals(toks)
    return info


def main():
    args = [a for a in sys.argv[1:] if not a.startswith('--')]
    only = None
    for a in sys.argv[1:]:
        if a.startswith('--only='): only = set(a[7:].split(','))
    spec = Spec(args[0], args[1])
    roots = args[2:]
    res = {}
    for root in roots:
        er = glob.escape(root)  # a path with [ ] in it is not a character class
        for d in sorted(glob.glob(os.path.join(er, '*'))) + sorted(glob.glob(os.path.join(er, '[[]*[]]', '*'))):
            if os.path.isdir(d) and (os.path.exists(os.path.join(d, 'resource.lua')) or os.path.exists(os.path.join(d, 'fxmanifest.lua'))):
                name = os.path.basename(d)
                if name in res: continue
                try:
                    m = manifest(d)
                except Exception as e:
                    print('manifest failed', d, e); continue
                files = {}
                for side in ('client', 'server'):
                    for f in m['bySide'][side]:
                        if f not in files:
                            src, toks = lua_files_info(f)
                            files[f] = analyse_file(f, toks)
                res[name] = {'dir': d, 'm': m, 'files': files, 'root': root}
    # global indexes over every resource found
    netServer, netClient, handlers, triggers = {}, {}, {}, {}
    exportsDef = {}
    for name, r in res.items():
        for side in ('client', 'server'):
            for f in r['m']['bySide'][side]:
                for kind, ev, line, nargs in r['files'][f]['events']:
                    key = (ev, side)
                    if kind == 'RegisterNetEvent':
                        (netServer if side == 'server' else netClient).setdefault(ev, []).append(name)
                        if nargs >= 2: handlers.setdefault(key, []).append(name)
                    elif kind == 'AddEventHandler':
                        handlers.setdefault(key, []).append(name)
                    else:
                        triggers.setdefault((kind, ev), []).append((name, side))
                for ex, line in r['files'][f]['exportsDef']:
                    exportsDef.setdefault((name, side), set()).add(ex)
    report = []
    for name, r in sorted(res.items()):
        if only and name not in only: continue
        if r['root'] != roots[0]: continue
        out = []
        gdefs = {'client': set(), 'server': set()}
        for side in ('client', 'server'):
            for f in r['m']['bySide'][side]:
                gdefs[side] |= r['files'][f]['globaldefs']
        # a local without a value in a for ... in loop: wrong on a core before 0.7.229, when the resource may run there
        oldest = version(r['m']['meta'].get('min_core_version')) or version(spec.stable_version)
        loopWarn = oldest is not None and oldest < LOOP_LOCAL_FIXED
        warnedFiles = set()
        for side in ('client', 'server'):
            cmds = set()
            for f in r['m']['bySide'][side]:
                cmds |= {c for c, _ in r['files'][f]['commands']}
            for f in r['m']['bySide'][side]:
                fi = r['files'][f]
                rel = os.path.relpath(f, r['dir'])
                detected = {n for n, _ in fi['detect']}
                if loopWarn and f not in warnedFiles:
                    warnedFiles.add(f)
                    older = 'v' + '.'.join(map(str, oldest))
                    for line, names in fi['loopLocals']:
                        n = ', '.join(names)
                        out.append(f'{side} {rel}:{line}: local {n} without a value in a for ... in loop: on Day8Core before 0.7.229 '
                                   f'({older} here) it is the list being walked, not nil; write local {n} = nil')
                for nm, line in fi['detect']:
                    if nm in LUA_STD or nm in gdefs[side]: continue
                    s = spec.sides(nm)
                    if not s:
                        out.append(f'{side} {rel}:{line}: detects {nm}, which Day8 does not have')
                    elif side not in s:
                        out.append(f'{side} {rel}:{line}: detects {nm}, which only exists on the {"/".join(sorted(s))}')
                    elif spec.fn[nm].get('status', 'available') != 'available':
                        out.append(f'{side} {rel}:{line}: detects {nm} ({spec.fn[nm]["status"]}: never there yet)')
                for nm, nargs, argl, line in fi['calls']:
                    if nm in LUA_KEYWORDS or nm in LUA_STD or nm in fi['locals'] or nm in gdefs[side] or nm in MANIFEST:
                        continue
                    if nm in ('exports',): continue
                    s = spec.sides(nm)
                    if not s:
                        out.append(f'{side} {rel}:{line}: calls {nm}, which Day8 does not have')
                        continue
                    if side not in s:
                        out.append(f'{side} {rel}:{line}: calls {nm}, which only exists on the {"/".join(sorted(s))}' + (' (detected)' if nm in detected else ''))
                        continue
                    st = spec.fn[nm].get('status', 'available')
                    if st != 'available':
                        out.append(f'{side} {rel}:{line}: calls {nm} ({st})' + (' (detected)' if nm in detected else ''))
                    if nm not in spec.stable and nm not in detected:
                        out.append(f'{side} {rel}:{line}: calls {nm}, newer than stable, without detection')
                    req, mx = spec.arity(nm)
                    if nm == 'Notify' and side == 'client': req, mx = 1, 2
                    last = argl[-1] if argl else []
                    openEnd = bool(last) and (last[-1][1] == ')' or (len(last) == 1 and last[0][1] == '...'))
                    if nargs < req and not openEnd:
                        out.append(f'{side} {rel}:{line}: {nm} with {nargs} argument(s), the spec needs {req} ({spec.fn[nm]["side"]})')
                    if nargs > mx:
                        out.append(f'{side} {rel}:{line}: {nm} with {nargs} argument(s), the spec takes {mx} ({spec.fn[nm]["side"]})')
                # calls through a local that holds a native from rawget
                decls = fi.get('aliasDecl', [])
                def alias_of(nm, at):
                    best = None
                    for di, ln, native in decls:
                        if ln == nm and di < at: best = native
                    return best
                for at, nm, argl, line in fi.get('callAt', []):
                    target, a = None, argl
                    if nm == 'pcall' and argl and len(argl[0]) == 1 and argl[0][0][0] == 'name':
                        target, a = alias_of(argl[0][0][1], at) or (argl[0][0][1] if argl[0][0][1] in spec.fn else None), argl[1:]
                    elif nm in fi['locals']:
                        target = alias_of(nm, at)
                    if not target or target not in spec.fn: continue
                    req, mx = spec.arity(target)
                    if target == 'Notify' and side == 'client': req, mx = 1, 2
                    last = a[-1] if a else []
                    openEnd = bool(last) and (last[-1][1] == ')' or (len(last) == 1 and last[0][1] == '...'))
                    if len(a) < req and not openEnd:
                        out.append(f'{side} {rel}:{line}: {target} (through {nm if nm != "pcall" else "pcall"}) with {len(a)} argument(s), the spec needs {req}')
                    if len(a) > mx:
                        out.append(f'{side} {rel}:{line}: {target} (through {nm if nm != "pcall" else "pcall"}) with {len(a)} argument(s), the spec takes {mx}')
                # events
                for kind, ev, line, nargs in fi['events']:
                    core = spec.events.get(ev)
                    if kind == 'AddEventHandler' and core and side not in core:
                        out.append(f'{side} {rel}:{line}: handles core event {ev}, which fires on the {" and ".join(sorted(core))}')
                    if kind == 'AddEventHandler' and not core:
                        trig = [x for x in triggers.get(('TriggerEvent', ev), []) if x[1] == side]
                        if not trig and ev not in (netServer if side == 'server' else netClient):
                            out.append(f'{side} {rel}:{line}: handler for {ev}: nothing in the known resources triggers it on the {side} (info)')
                    if kind in ('TriggerEvent',) and core:
                        out.append(f'{side} {rel}:{line}: TriggerEvent of core event {ev} (resources cannot raise core events)')
                    if kind == 'TriggerServerEvent' and ev not in netServer:
                        out.append(f'{side} {rel}:{line}: TriggerServerEvent {ev}: no server script registers it (RegisterNetEvent)')
                    if kind in ('TriggerClientEvent', 'TriggerLatentClientEvent') and ev not in netClient:
                        out.append(f'{side} {rel}:{line}: TriggerClientEvent {ev}: no client script registers it (RegisterNetEvent)')
                    if kind == 'RegisterNetEvent' and side == 'server' and not triggers.get(('TriggerServerEvent', ev)):
                        out.append(f'{side} {rel}:{line}: net event {ev}: no client script sends it (info)')
                    if kind == 'RegisterNetEvent' and side == 'client' and not triggers.get(('TriggerClientEvent', ev)) and not triggers.get(('TriggerLatentClientEvent', ev)):
                        out.append(f'{side} {rel}:{line}: net event {ev}: no server script sends it (info)')
                # exports
                for target, fnName, line in fi['exportsUse']:
                    if target not in res:
                        out.append(f'{side} {rel}:{line}: uses exports[{target!r}]:{fnName}: resource not found in the known repos (info)')
                        continue
                    if fnName not in exportsDef.get((target, side), set()):
                        other = 'server' if side == 'client' else 'client'
                        where = ' (it is a ' + other + ' export)' if fnName in exportsDef.get((target, other), set()) else ''
                        out.append(f'{side} {rel}:{line}: exports[{target!r}]:{fnName} does not exist on the {side}{where}')
                for km, line in fi['keymaps']:
                    if km not in cmds:
                        out.append(f'{side} {rel}:{line}: RegisterKeyMapping {km!r}: no RegisterCommand {km!r} in this resource')
                # Reserved keys (F1 console, F8, Escape): RegisterKeyMapping throws, and the rest of the file never runs.
                for km, kind, val, line in fi.get('keymapKeys', []):
                    key, where = val, ''
                    if kind == 'config':
                        key = None
                        for cf in ('config.default.lua', 'config.lua'):
                            p = os.path.join(r['dir'], cf)
                            if os.path.exists(p):
                                mm = re.search(r'\b' + re.escape(val) + r"\s*=\s*['\"]([^'\"]+)['\"]", open(p, encoding='utf-8', errors='replace').read())
                                if mm: key, where = mm.group(1), f' (Config.{val} in {cf})'; break
                    if key and key.upper() in RESERVED_KEYS:
                        out.append(f'{side} {rel}:{line}: RegisterKeyMapping {km!r} on {key}{where}: reserved by Day8, the call throws and the rest of the file does not run')
        # NUI: what the page posts to
        ui = r['m']['ui_page']
        if ui:
            cbs = set()
            for f in r['m']['bySide']['client']:
                cbs |= {c for c, _ in r['files'][f]['nuicb']}
            webdir = os.path.dirname(os.path.join(r['dir'], ui))
            posted = set()
            for wf in glob.glob(os.path.join(webdir, '**', '*.*'), recursive=True):
                if not wf.endswith(('.js', '.html')): continue
                txt = open(wf, encoding='utf-8', errors='replace').read()
                for mm in re.finditer(r'https://(?:\$\{[^}]+\}|[A-Za-z0-9_\-]+)/([A-Za-z0-9_\-]+)', txt):
                    posted.add((mm.group(1), os.path.relpath(wf, r['dir'])))
            for cb, wf in sorted(posted):
                if cb not in cbs and not cb.startswith('__day8'):
                    out.append(f'nui {wf}: posts to {cb!r}, no RegisterNUICallback({cb!r}) in the client scripts')
            r['posted'] = posted
        report.append((name, r['m']['meta'], out))
    for name, meta, out in report:
        print(f'== {name} {meta.get("version", "?")} (min core {meta.get("min_core_version", "-")})')
        for o in out:
            print('   ' + o)


if __name__ == '__main__':
    main()


def usage_dump(spec_path, stable_path, root):
    spec = Spec(spec_path, stable_path)
    for d in sorted(glob.glob(os.path.join(root, '*'))):
        if not os.path.exists(os.path.join(d, 'resource.lua')): continue
        m = manifest(d)
        for side in ('client', 'server'):
            used = {}
            for f in m['bySide'][side]:
                src, toks = lua_files_info(f)
                fi = analyse_file(f, toks)
                for nm, nargs, argl, line in fi['calls']:
                    if nm in spec.fn and nm not in fi['locals']: used[nm] = used.get(nm, 0) + 1
                for nm, line in fi['detect']:
                    used['?' + nm] = used.get('?' + nm, 0) + 1
            print(os.path.basename(d), side, len(m['bySide'][side]), 'files:', ' '.join(sorted(used)))
