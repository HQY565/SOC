import pathlib,struct
fw=pathlib.Path(__file__).resolve().parents[1]/'fw'
raw=bytearray()
lines=(fw/'S2_local.hex').read_text().splitlines()
assert lines[-1]==':00000001FF'
for line in lines[:-1]:
    assert line.startswith(':')
    r=bytes.fromhex(line[1:])
    assert not sum(r)%256 and len(r)==r[0]+5 and r[3]==0
    assert int.from_bytes(r[1:3],'big')==len(raw)
    raw+=r[4:-1]
assert raw==(fw/'boot.bin').read_bytes()
assert raw==b''.join(struct.pack('<I',int(x,16)) for x in (fw/'boot_words.txt').read_text().splitlines())
elf=(fw/'boot.elf').read_bytes()
entry,po=struct.unpack_from('<II',elf,24)
assert entry==0x60020000 and len(raw)<=4096
_,o,v,p,n,_,_,_=struct.unpack_from('<8I',elf,po)
assert v==p==entry and raw==elf[o:o+n]
print('PASS ELF entry 0x60020000, Intel HEX local offset 0, binary and words identical, bytes',len(raw))
