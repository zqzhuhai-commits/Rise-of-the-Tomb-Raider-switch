import sys, zlib, struct
def load(p):
    d=open(p,'rb').read()
    assert d[:2]==b'P6'
    i=2; vals=[]
    while len(vals)<3:
        while d[i:i+1].isspace(): i+=1
        if d[i:i+1]==b'#':
            while d[i:i+1] not in (b'\n',b''): i+=1
            continue
        j=i
        while not d[j:j+1].isspace(): j+=1
        vals.append(int(d[i:j])); i=j
    i+=1
    w,h,_=vals
    return w,h,d[i:i+w*h*3]
def save(p,w,h,rgb):
    raw=b''.join(b'\x00'+rgb[y*w*3:(y+1)*w*3] for y in range(h))
    def chunk(t,data):
        c=struct.pack('>I',len(data))+t+data
        return c+struct.pack('>I',zlib.crc32(t+data)&0xffffffff)
    png=b'\x89PNG\r\n\x1a\n'+chunk(b'IHDR',struct.pack('>IIBBBBB',w,h,8,2,0,0,0))+chunk(b'IDAT',zlib.compress(raw,6))+chunk(b'IEND',b'')
    open(p,'wb').write(png)
w,h,rgb=load(sys.argv[1]); save(sys.argv[2],w,h,rgb)
print('ok',w,h)
