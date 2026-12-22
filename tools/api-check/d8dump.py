import sys, os, glob, json
sys.path.insert(0, os.path.dirname(__file__))
import d8check as C
spec = C.Spec(sys.argv[1], sys.argv[2])
root = sys.argv[3]
skip = set(sys.argv[4].split(',')) if len(sys.argv) > 4 else set()
COMMON = {'AddEventHandler','RegisterNetEvent','TriggerServerEvent','TriggerClientEvent','TriggerEvent','CreateThread','Wait',
          'GetCurrentResourceName','RegisterCommand','RegisterNUICallback','SendNUIMessage','SetNuiFocus','IsNuiFocused','print',
          'GetGameTimer','exports','SendChatMessage','PlayerPedId','GetEntityCoords','GetEntityHeading','SetTimeout','vector3'}
def text(tokens):
    s = ' '.join(t[1] if t[0] != 'str' else repr(t[1]) for t in tokens)
    return s if len(s) < 60 else s[:57] + '...'
sigs = {}
for d in sorted(glob.glob(os.path.join(glob.escape(root), '*'))):  # escape: '[orp]' is not a character class
    name = os.path.basename(d)
    if name in skip or not os.path.exists(os.path.join(d, 'resource.lua')): continue
    m = C.manifest(d)
    for side in ('client', 'server'):
        for f in m['bySide'][side]:
            src, toks = C.lua_files_info(f)
            fi = C.analyse_file(f, toks)
            decls = fi.get('aliasDecl', [])
            def alias_of(nm, at):
                best = None
                for di, ln, native in decls:
                    if ln == nm and di < at: best = native
                return best
            for at, nm, argl, line in fi.get('callAt', []):
                target, a = None, argl
                if nm == 'pcall' and argl and len(argl[0]) == 1 and argl[0][0][0] == 'name':
                    target = alias_of(argl[0][0][1], at) or (argl[0][0][1] if argl[0][0][1] in spec.fn else None); a = argl[1:]
                elif nm in fi['locals']:
                    target = alias_of(nm, at)
                elif nm in spec.fn:
                    target = nm
                if not target or target in COMMON or target not in spec.fn: continue
                sigs[target] = spec.fn[target]
                print(f'{name:14} {side:6} {os.path.relpath(f, d)}:{line:<5} {target}(' + ' | '.join(text(x) for x in a) + ')')
print()
for n, f in sorted(sigs.items()):
    ps = ', '.join((p.get('name') or '?') + ':' + (p.get('type') or '?') for p in f.get('params', []))
    rs = '; '.join((r.get('type') or '') + ' ' + (r.get('description') or '')[:140] for r in f.get('returns', []))
    print(f'SIG {n} [{f["side"]}] ({ps}) -> {rs}')
