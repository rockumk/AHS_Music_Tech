from PIL import Image,ImageDraw,ImageFont
chars=[chr(i) for i in range(32,127)]+list('♭♯°øΔ⁷−')
def face(name):
 return ImageFont.truetype('/usr/share/fonts/truetype/dejavu/DejaVu'+name+'-Bold.ttf',60)
with open('glyphs.inc','w') as out:
 print('struct Glyph {int w,h;const unsigned char* a;};',file=out)
 for j,name in enumerate(['Sans','SansCondensed','Serif','SansMono']):
  dims=[]
  for i,ch in enumerate(chars):
   font=face('Sans' if ch in '♭♯' else name)
   a,b,c,d=font.getbbox(ch,anchor='ls')
   w=max(c,round(font.getlength(ch)))-min(0,a)
   img=Image.new('L',(w,80))
   ImageDraw.Draw(img).text((-min(0,a),60),ch,anchor='ls',font=font,fill=255,stroke_width=1 if ch in '♭♯' else 0)
   if ch in '♭♯':
    x,_,r,_=img.getbbox()
    img=img.crop((x-2,0,r+2,80))
   dims.append(img.width)
   print('static const unsigned char f%d_%d[]={'%(j,i),','.join(map(str,img.tobytes())),'};',file=out)
  print('static const Glyph face%d[]={'%j,file=out)
  for i,w in enumerate(dims):print('{%d,80,f%d_%d},'%(w,j,i),file=out)
  print('};',file=out)
 print('static const Glyph* faces[]={face0,face1,face2,face3};',file=out)
