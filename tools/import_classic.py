"""Read the supplied Buildbox export without modifying it."""
from pathlib import Path
import json, os, re, collections
from bb import read, links, plistlib
base = Path(__file__).resolve().parents[1]
os.chdir(base.parent/'Eclipse Project/Super Adventure/android/assets/data')
def val(d,k,default='0'):
    a=d.get(k,{})
    return a.get('value',a.get('selectedStringValue',default))
def vec(s):
    return [float(n) for n in re.findall(r'-?\d+(?:\.\d+)?',s)]
def arr(d,k,default='{0,0}'):
    return vec(val(d,k,default))
sections=read('LevelSection')
members=links('LevelSection')
units=read('ObjectAssetUnit')
refs=links('ObjectAssetUnit')
powers=links('ObjectAssetPowerup')
obstacles=read('AssetObstacle')
anim=links('Animation')
images=links('ObjectImage')
sprites=links('SpriteContainer')
frames=plistlib.loads(Path('atlases/atlas_ID107.plist').read_bytes().replace(b'dtd"/>',b'dtd">'))['frames']
assets={}
for k,d in links('AssetObstacle').items():
    image=next(x for x in anim[val(d,'Idle Animation')]['children'] if x in images)
    ids=sprites[val(images[image],'Image')]['sprites']
    shape=obstacles[k]['Collision Shape']
    assets[k]=dict(points=[vec(p) for p in shape['points']],frames=[vec(frames['PTModelSprite_ID'+s]['frame']) for s in ids])
components={**read('ComponentSpawner'),**read('ComponentWakeup')}
records={k:('Group',v) for k,v in read('ObjectGroup').items()}
for t in ['Character','Powerup','ScreenJump','Logic','Light','Particles','Teleport','Mirror']:
    for k,d in read('ObjectAsset'+t).items():
        records[k]=(t,d)
worlds=[]
counts=collections.Counter()
for screen in sorted(read('ScreenScene')):
    world=dict(id=screen,sections=[])
    parts=[k for k,d in sections.items() if d['parentScreenId']==screen]
    for k in sorted(parts,key=lambda i:int(val(sections[i],'Name').replace('Start','0'))):
        part=dict(id=k,name=val(sections[k],'Name'),width=float(val(sections[k],'Width')),objects=[],joints=members[k].get('childLinkers',[]))
        for uid in members[k]['children']:
            if uid in units:
                d=units[uid]
                kind=val(d,'Object Type')[1:-10]
                ref=refs[uid]
                obj=dict(asset=val(ref,'Asset'),collision=val(d,'Collision Type')!='kNoCollision',physics=val(d,'Movement Type')=='kMovementPhysics',
                         velocity=arr(d,'Linear Velocity'),angular=float(val(d,'Angular Velocity')),components=[components[i] for i in ref.get('components',[]) if i in components])
            else:
                kind,d=records[uid]
                obj=dict(asset=val(powers.get(uid,{}),'Asset'))
                if kind=='Logic':
                    obj.update(target=val(d,'Affected asset'),modifier=d)
            obj.update(id=uid,type=kind,p=arr(d,'Position'),s=arr(d,'Scale','{1,1}'),r=float(val(d,'Rotation')))
            counts[kind]+=1
            part['objects'].append(obj)
        world['sections'].append(part)
    worlds.append(world)
assert len(sections)==19 and counts['Platform']==1908 and sum(counts.values())==3450
clips={}
for slot,ref in links('AssetCharacter')['111'].items():
    if not slot.endswith(' Animation'): continue
    key=ref['value']
    clip=read('Animation')[key]
    clip['frames']=[sprite for img in anim[key]['children'] if img in images for sprite in sprites[val(images[img],'Image')]['sprites']]
    clips[slot]=clip
data=dict(clips=clips,worlds=worlds,assets=assets,joints=links('Linker'),motion=read('ComponentCharacterGameplaySettings'),animations=links('AssetCharacter'))
(base/'campaign/classic.json').write_text(json.dumps(data,separators=(',',':')),encoding='utf8')
print(counts)
for w in worlds:
 print(w['id'],[(s['name'],len(s['objects']),len(s['joints']),[(o['type'],o['p']) for o in s['objects'] if o['type'] in ['Character','ScreenJump']]) for s in w['sections']])


