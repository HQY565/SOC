# Extract the load image directly from the 32-bit ELF. Local Intel HEX offset 0 = S2 base.
import struct, pathlib
P=pathlib.Path
b=P('boot.elf').read_bytes()
assert b[:6]==b'\x7fELF\x01\x01'
assert struct.unpack_from('<H',b,18)[0]==243
entry,po=struct.unpack_from('<II',b,24)
assert entry==0x60020000
sz,num=struct.unpack_from('<HH',b,42)
rom=bytearray(4096)
end=0
for n in range(num):
    t,f,v,p,l,m,flags,a=struct.unpack_from('<8I',b,po+n*sz)
    if t!=1 or l==0:continue
    off=p-entry
    assert p==v and 0<=off and off+l<=4096 and len(b[f:f+l])==l
    rom[off:off+l]=b[f:f+l]; end=max(end,off+l)
assert end>0 and (rom[0]&3)==3
rom=rom[:(end+3)&~3]
P('boot.bin').write_bytes(rom)
P('boot_words.txt').write_text(''.join('%08X\n'%w for w, in struct.iter_unpack('<I',rom)))
lines=[]
for off in range(0,len(rom),16):
    d=rom[off:off+16]
    r=struct.pack('>BHB',len(d),off,0)+d
    lines.append(':'+(r+bytes([-sum(r)&255])).hex().upper())
P('S2_local.hex').write_text('\n'.join(lines+[':00000001FF','']))
print('S2 @ %08X, %d bytes, first word %08X'%(entry,len(rom),int.from_bytes(rom[:4],'little')))
