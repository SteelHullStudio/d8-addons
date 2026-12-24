#!/usr/bin/env python3
"""Self-test of d8check.py on small made-up resources and a small spec: python3 tools/api-check/selftest.py"""
import json, os, subprocess, sys, tempfile

HERE = os.path.dirname(os.path.abspath(__file__))

SPEC = {'version': '0.7.214', 'functions': [
    {'name': 'GetResourceKvp', 'side': 'shared', 'params': [{'name': 'key', 'type': 'string'}, {'name': 'place?', 'type': 'string'}]},
    {'name': 'SetPlayerPosition', 'side': 'server', 'params': [{'name': 'source', 'type': 'number'}, {'name': 'pos', 'type': 'table'},
                                                                {'name': 'rotY', 'type': 'number?'}]},
    {'name': 'RegisterKeyMapping', 'side': 'client', 'params': [{'name': 'command', 'type': 'string'}, {'name': 'description', 'type': 'string'},
                                                                 {'name': 'mapper', 'type': 'string'}, {'name': 'key', 'type': 'string'}]},
    {'name': 'RegisterCommand', 'side': 'shared', 'params': [{'name': 'name', 'type': 'string'}, {'name': 'handler', 'type': 'function'},
                                                              {'name': 'restricted', 'type': 'boolean?'}]},
    {'name': 'SetBlockInfo', 'side': 'server', 'status': 'planned', 'params': [{'name': 'pos', 'type': 'table'}]},
], 'events': [
    {'name': 'interactionPressed', 'side': 'server'},
    {'name': 'interactionPressed', 'side': 'client'},
    {'name': 'playerJoined', 'side': 'server'},
]}

FILES = {
    # one resource that calls the other's export through a multiple assignment
    '[test]/t-calls/resource.lua': "name 't-calls'\nversion '0.1.0'\nconfig 'config.lua'\nclient_scripts { 'client/*.lua' }\nserver_scripts { 'server/*.lua' }\n",
    '[test]/t-calls/config.default.lua': "Config = {\n    PanelKey = 'F8',\n    OtherKey = 'F6',\n}\n",
    '[test]/t-calls/server/main.lua': (
        "local core, dispatch = exports['t-core'], exports['t-dispatch']\n"
        "dispatch:AddCall('police')\n"                       # exists on t-dispatch: no fault
        "core:Missing()\n"                                   # does not exist on t-core: fault
        "local a = GetResourceKvp('k')\n"                    # place? is optional: no fault
        "SetPlayerPosition(1, 2, 3, 4)\n"                    # four arguments: fault
        "SetBlockInfo({ x = 1 })\n"                          # planned: fault
        "RegisterCommand('srvonly', function() end)\n"),
    '[test]/t-calls/client/main.lua': (
        "RegisterKeyMapping('srvonly', 'Server command', 'keyboard', 'F5')\n"          # no client command: fault
        "RegisterCommand('panel', function() end)\n"
        "RegisterKeyMapping('panel', 'Panel', 'keyboard', Config.PanelKey)\n"          # F8 from the config: fault
        "RegisterCommand('other', function() end)\n"
        "RegisterKeyMapping('other', 'Other', 'keyboard', Config.OtherKey)\n"          # F6: no fault
        "RegisterCommand('lit', function() end)\n"
        "RegisterKeyMapping('lit', 'Literal', 'keyboard', 'escape')\n"),              # Escape: fault
    # an event that fires on both sides under one name, and one that only fires on the server
    '[test]/t-events/resource.lua': "name 't-events'\nversion '0.1.0'\nclient_scripts { 'client.lua' }\nserver_scripts { 'server.lua' }\n",
    '[test]/t-events/server.lua': "AddEventHandler('interactionPressed', function(p, id) end)\n",
    '[test]/t-events/client.lua': "AddEventHandler('interactionPressed', function(id) end)\nAddEventHandler('playerJoined', function(p) end)\n",
    '[test]/t-core/resource.lua': "name 't-core'\nversion '0.1.0'\nserver_scripts { 'server/*.lua' }\n",
    '[test]/t-core/server/main.lua': "exports('GetJob', function() end)\n",
    '[test]/t-dispatch/resource.lua': "name 't-dispatch'\nversion '0.1.0'\nserver_scripts { 'server/*.lua' }\n",
    '[test]/t-dispatch/server/main.lua': "exports('AddCall', function() end)\n",
    # locals without a value in loops: wrong before 0.7.229 inside a for ... in loop only
    't-loops/resource.lua': "name 't-loops'\nversion '0.1.0'\nserver_scripts { 'main.lua' }\n",
    't-loops/main.lua': (
        "for _, v in ipairs({}) do\n"
        "    local best\n"                                          # line 2: warning
        "    local a, b = 1\n"                                      # a value: fine
        "    local function f() local inner end\n"                  # its own function: fine
        "    while true do local deep break end\n"                  # line 5, deeper in the loop: warning
        "end\n"
        "for i = 1, 3 do local plain end\n"                         # a counting loop: fine
        "local top\n"                                               # outside a loop: fine
        "for k in pairs({}) do if k then local q, r end end\n"),   # line 9: warning, both names
    't-loops-new/resource.lua': "name 't-loops-new'\nversion '0.1.0'\nmin_core_version '0.7.229'\nserver_scripts { 'main.lua' }\n",
    't-loops-new/main.lua': "for _, v in ipairs({}) do local later end\n",   # needs 0.7.229: fine
}

EXPECT = [  # (text that must be in the report, true when it must be there, false when it must not)
    ("exports['t-core']:Missing does not exist on the server", True),
    ("exports['t-dispatch']:AddCall", False),
    ("exports['t-core']:AddCall", False),
    ('GetResourceKvp with 1 argument', False),
    ('SetPlayerPosition with 4 argument(s), the spec takes 3', True),
    ('SetBlockInfo', True),
    ("RegisterKeyMapping 'srvonly': no RegisterCommand 'srvonly'", True),
    ("RegisterKeyMapping 'panel' on F8 (Config.PanelKey in config.default.lua): reserved", True),
    ("RegisterKeyMapping 'other' on", False),
    ("RegisterKeyMapping 'lit' on escape: reserved", True),
    ('main.lua:2: local best without a value in a for ... in loop: on Day8Core before 0.7.229 (v0.7.214 here)', True),
    ('local a, b without', False),
    ('local inner without', False),
    ('main.lua:5: local deep without a value', True),
    ('local plain without', False),
    ('local top without', False),
    ('main.lua:9: local q, r without a value', True),
    ('write local q, r = nil', True),
    ('local later without', False),
    ('server.lua:1: handles core event interactionPressed', False),
    ('client client.lua:1: handles core event interactionPressed', False),
    ('client client.lua:2: handles core event playerJoined, which fires on the server', True),
]


def main():
    fails = 0
    with tempfile.TemporaryDirectory() as tmp:
        root = os.path.join(tmp, 'res [x]')  # brackets in the path itself must not matter either
        for rel, text in FILES.items():
            p = os.path.join(root, rel)
            os.makedirs(os.path.dirname(p), exist_ok=True)
            open(p, 'w').write(text)
        spec = os.path.join(tmp, 'spec.json')
        json.dump(SPEC, open(spec, 'w'))
        out = subprocess.run([sys.executable, '-I', os.path.join(HERE, 'd8check.py'), spec, spec, root],
                             capture_output=True, text=True)
        report = out.stdout + out.stderr
        if '== t-calls' not in report:
            print('FAIL resources under [test] were not found\n' + report); return 1
        for text, want in EXPECT:
            ok = (text in report) == want
            fails += not ok
            print(('ok   ' if ok else 'FAIL ') + ('has ' if want else 'lacks ') + text)
        if fails:
            print('\n' + report)
    print(f'{len(EXPECT) - fails}/{len(EXPECT)} passed')
    return 1 if fails else 0


if __name__ == '__main__':
    sys.exit(main())
