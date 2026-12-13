from pathlib import Path
import sys
from PIL import Image, ImageDraw
p=Path(__file__).resolve().parent
expected=(p/'max7219_demo_expected.hex').read_text().split()
actual=(p/'max7219_demo_received.txt').read_text().split()
if len(actual)!=208 or actual!=expected:
    sys.exit('La secuencia recibida no coincide con las 208 tramas esperadas; revisar el log.')
names=[s.split(' ',1)[1] for s in (p/'max7219_demo_catalogo_esperado.txt').read_text().splitlines() if s[:2].isdigit()]
assert len(names)==26
im=Image.new('RGB',(840,13*120),(245,245,245));d=ImageDraw.Draw(im)
for i,name in enumerate(names):
    x=20+(i%2)*420;y=12+(i//2)*120
    d.text((x,y),f'{i+1:02d} {name}',fill=(20,20,20))
    d.rectangle((x,y+20,x+386,y+118),fill=(20,20,20))
    for r in range(8):
        f=actual[8*i+r]
        for c in range(32):
            b=int(f[(c//8)*4+2:(c//8)*4+4],16)
            xx=x+2+c*12;yy=y+22+r*12
            d.rectangle((xx,yy,xx+9,yy+9),fill=(255,45,45) if b&(128>>(c%8)) else (48,24,24))
im.save(p/'max7219_demo_catalogo_recibido.png')
print('OK: max7219_demo_catalogo_recibido.png')
