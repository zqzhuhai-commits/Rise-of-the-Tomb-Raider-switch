import sys
p=sys.argv[1]
d=open(p,'rb').read()
# parse P6 header
idx=0
fields=[]
while len(fields)<4:
    while d[idx:idx+1].isspace(): idx+=1
    if d[idx:idx+1]==b'#':
        while d[idx:idx+1]!=b'\n': idx+=1
        continue
    s=idx
    while not d[idx:idx+1].isspace(): idx+=1
    fields.append(d[s:idx])
idx+=1
w,h=int(fields[1]),int(fields[2])
px=d[idx:]
n=w*h
step=max(1,n//40000)
rs=gs=bs=0;c=0;nb=0
for i in range(0,n,step):
    r,g,b=px[3*i],px[3*i+1],px[3*i+2]
    rs+=r;gs+=g;bs+=b;c+=1
    if r+g+b>12: nb+=1
print(p.split('/')[-1], w, h, 'mean=%.1f/%.1f/%.1f'%(rs/c,gs/c,bs/c), 'nonblack=%.1f%%'%(100*nb/c))
