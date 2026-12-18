"""Static project validation (not Flutter/native compilation)."""
import json, plistlib, re, xml.etree.ElementTree as ET
from pathlib import Path
root=Path(__file__).resolve().parents[1]
for p in root.rglob('*'):
    if p.is_file() and p.suffix in ('.plist','.entitlements','.xcprivacy'):
        plistlib.loads(p.read_bytes())
    elif p.is_file() and p.suffix in ('.xml','.storyboard','.xcscheme'):
        ET.parse(p)
    elif p.is_file() and p.suffix=='.json':
        json.loads(p.read_text(encoding='utf-8'))
print('XML, plist and JSON parse OK')
# Parse OpenStep Xcode project dictionaries/arrays with a small strict lexer.
p=root/'ios/Runner.xcodeproj/project.pbxproj'
s=re.sub(r'/\*.*?\*/|//[^\n]*','',p.read_text(),flags=re.S)
token=re.compile(r'\s*("(?:\\.|[^"\\])*"|[{}()=;,]|[^\s{}()=;,"]+)')
tokens=[]; pos=0
while pos<len(s):
    m=token.match(s,pos)
    if not m:
        assert not s[pos:].strip(),s[pos:pos+70]
        break
    tokens.append(m.group(1));pos=m.end()
i=0
def take(x=None):
    global i
    t=tokens[i];i+=1
    if x is not None: assert t==x,(i,t,x)
    return t
def value():
    t=take()
    if t=='{':
        d={}
        while tokens[i]!='}':
            k=take();take('=');v=value();take(';');assert k not in d,k;d[k]=v
        take('}');return d
    if t=='(':
        a=[]
        while tokens[i]!=')':
            a.append(value())
            if tokens[i]==',':take(',')
            else:assert tokens[i]==')'
        take(')');return a
    assert t not in '}=;,)',t
    return t
doc=value();assert i==len(tokens)
objects=doc['objects'];assert doc['rootObject'] in objects
ids=re.findall(r'\b[A-F0-9]{24}\b',s)
assert set(ids)<=set(objects),(set(ids)-set(objects))
for k in objects: assert re.fullmatch('[A-F0-9]{24}',k),k
targets=[v for v in objects.values() if v.get('isa')=='PBXNativeTarget']
assert {v['name'] for v in targets}=={'Runner','RunnerTests','ShiftWidget'}
print('Xcode project syntax, targets and ID references OK')
for target, name in [('Runner','com.haff77ourteam'),('ShiftWidget','com.haff77ourteam.ShiftWidget')]:
    item=next(x for x in targets if x['name']==target)
    for config in objects[item['buildConfigurationList']]['buildConfigurations']:
        assert objects[config]['buildSettings']['PRODUCT_BUNDLE_IDENTIFIER']==name
assert 'applicationId = "com.haff77ourteam"' in (root/'android/app/build.gradle.kts').read_text()
for target in ['Runner','ShiftWidget']:
    e=plistlib.loads((root/f'ios/{target}/{target}.entitlements').read_bytes())
    assert e['com.apple.security.application-groups']==['group.com.haff77ourteam']
print('Package IDs and App Group OK')
