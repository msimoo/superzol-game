import glob,plistlib
def read(t,s='attributes'):
 return {i['id']:i for f in glob.glob('PTModel'+t+'.*.'+s+'.xml') for i in plistlib.loads(open(f,'rb').read().replace(b'dtd"/>',b'dtd">'))['ROOT']}
def links(t):return read(t,'connections')
