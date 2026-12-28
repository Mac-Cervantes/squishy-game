# Builds tools/out/test.luau: Roblox's public API list + every source file + the stand-in Roblox
# world (harness.luau) + the play-through (driver.luau), as one file the luau CLI can run.
import json, os, glob, sys
root = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', '..')
out_dir = os.path.join(root, 'tools', 'out')
os.makedirs(out_dir, exist_ok=True)
dump = json.load(open(os.path.join(out_dir, 'api-dump.json')))

def q(s):
    n = 3
    while (']' + '=' * n + ']') in s: n += 1
    return '[' + '=' * n + '[' + '\n' + s + ']' + '=' * n + ']'

# --room=base|full|tycoon|floor2 and --paint=N choose what the first tent shows in the scene picture
opt = dict(a[2:].split('=', 1) for a in sys.argv if a.startswith('--') and '=' in a)
lines = ['local WANT_SCENE = %s' % ('true' if '--scene' in sys.argv else 'false'), 'local SCENE_ROOM, SCENE_PAINT = %s, %d' % (json.dumps(opt.get('room', '')), int(opt.get('paint', 0))), 'local API = {}']
for c in dump['Classes']:
    mem = []
    for m in c['Members']:
        t = m['MemberType']
        tags = m.get('Tags') or []
        sec = m.get('Security')
        if isinstance(sec, dict): sec = sec.get('Write') if sec.get('Read') == 'None' else sec.get('Read')
        flag = ''
        if sec not in (None, 'None'): flag += 'S'
        if 'Deprecated' in tags: flag += 'D'
        if 'ReadOnly' in tags: flag += 'R'
        if t == 'Property':
            vt = m['ValueType']
            mem.append('[%s]="P|%s|%s|%s|%s"' % (json.dumps(m['Name']), vt['Category'], vt['Name'], flag, (str(m.get('Default', '')).lower() if isinstance(m.get('Default'), bool) else str(m.get('Default', ''))).replace('\\', '').replace('"', '').replace('\n', ' ')[:60]))
        else:
            mem.append('[%s]="%s|||%s|"' % (json.dumps(m['Name']), t[0], flag))
    lines.append('API[%s]={s=%s,m={%s}}' % (json.dumps(c['Name']), json.dumps(c['Superclass']), ','.join(mem)))
lines.append('local ENUMS = {}')
for e in dump['Enums']:
    lines.append('ENUMS[%s]={%s}' % (json.dumps(e['Name']), ','.join('[%s]=%d' % (json.dumps(i['Name']), i['Value']) for i in e['Items'])))

lines.append('local SOURCES = {}')
for kind in ('shared', 'server', 'client'):
    for f in sorted(glob.glob(os.path.join(root, 'src', kind, '*.lua'))):
        lines.append('SOURCES[%s]=%s' % (json.dumps(kind + '/' + os.path.basename(f)), q(open(f).read())))
lines.append(open(os.path.join(root, 'tools', 'check', 'harness.luau')).read())
lines.append(open(os.path.join(root, 'tools', 'check', 'driver.luau')).read())
open(os.path.join(out_dir, 'test.luau'), 'w').write('\n'.join(lines))
