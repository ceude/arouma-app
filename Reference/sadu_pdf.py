"""one woven sheet per page, with sRGB embedded and trim / bleed boxes for the printer"""
import fitz, cv2, numpy as np, os
from PIL import ImageCms
def write(fn,jpg,W,H,b=0,title='السدو'):
    mm=72/25.4; d=fitz.open(); pw,ph=(W+2*b)*mm,(H+2*b)*mm; p=d.new_page(width=pw,height=ph); x=p.insert_image(p.rect,filename=jpg)
    icc=ImageCms.ImageCmsProfile(ImageCms.createProfile('sRGB')).tobytes(); n=d.get_new_xref(); d.update_object(n,'<</N 3/Alternate/DeviceRGB>>'); d.update_stream(n,icc,new=True)
    d.xref_set_key(x,'ColorSpace','[/ICCBased %d 0 R]'%n)
    oi=d.get_new_xref(); d.update_object(oi,'<</Type/OutputIntent/S/GTS_PDFX/OutputConditionIdentifier(sRGB IEC61966-2.1)/Info(sRGB IEC61966-2.1)/DestOutputProfile %d 0 R>>'%n); d.xref_set_key(d.pdf_catalog(),'OutputIntents','[%d 0 R]'%oi)
    if b: p.set_bleedbox(p.mediabox); p.set_trimbox(fitz.Rect(b*mm,b*mm,(W+b)*mm,(H+b)*mm))
    d.set_metadata(dict(title=title,creator='Arouma',producer='Arouma')); d.save(fn,garbage=1,deflate=False); d.close()
