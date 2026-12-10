"""Recorta una hoja de objetos lanzables (fondo verde, filas = luchadores, 8 columnas:
4 de vuelo + 4 de impacto) y guarda una tira de 8 cuadros de 192x192 por luchador.
Uso: python3 procesar_lanzables.py hoja.png carpeta_salida id1 id2 ..."""
import sys
from PIL import Image; import numpy as np
from scipy import ndimage
src, out, ids = sys.argv[1], sys.argv[2], sys.argv[3:]
a=np.array(Image.open(src).convert('RGB')).astype(float)
r,g,b=a[...,0],a[...,1],a[...,2]
verde=g-np.maximum(r,b)
al=np.clip(1-(verde-30)/60,0,1)
img=np.dstack([r,np.minimum(g,np.maximum(r,b)+8),b,al*255]).astype(np.uint8)
mask=al>0.1
def cortes(p,n):
  L=len(p); o=[0]
  for k in range(1,n):
    gs=int(L*k/n); w=int(L/n*0.3); o.append(gs-w+int(np.argmin(p[gs-w:gs+w])))
  return o+[L]
rows=cortes(mask.sum(1),len(ids)); cols=cortes(mask.sum(0),8)
C=192
for i,n in enumerate(ids):
  cells=[]
  for j in range(8):
    ca=img[rows[i]:rows[i+1],cols[j]:cols[j+1]].copy()
    lab,k=ndimage.label(ca[...,3]>25)
    for li in range(1,k+1):
      if (lab==li).sum()<40: ca[lab==li,3]=0
    c=Image.fromarray(ca); cells.append(c.crop(c.getbbox()))
  big=max(max(c.width,c.height) for c in cells)
  f=min(1.0,(C-8)/big)                       # misma escala para toda la fila
  sheet=Image.new('RGBA',(C*8,C))
  for j,c in enumerate(cells):
    c=c.resize((max(1,round(c.width*f)),max(1,round(c.height*f))),Image.LANCZOS)
    sheet.alpha_composite(c,(j*C+(C-c.width)//2,(C-c.height)//2))
  sheet.save(f'{out}/{n}.png')
  print(n,'escala',round(f,2))
