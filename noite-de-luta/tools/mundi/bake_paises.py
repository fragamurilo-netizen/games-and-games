# bake_paises.py DIR/wa SAIDA.png SAIDA.json : de que país é cada pedaço de terra (o valor do pixel é a posição na lista).
# Mesma projeção e mesmo recorte do bake_map.py. As cores de verdade saem no jogo: isto é só o índice.
import json,sys
import numpy as np
from PIL import Image,ImageDraw
from scipy.ndimage import distance_transform_edt as edt
from bake_map import topo,ring,polys,LAT0,LAT1
W,H,S=2048,1024,2
# ISO numérico -> código do jogo. O Reino Unido é um país só no mapa: vale o da Inglaterra.
COD='''716 ZIM 894 ZAM 887 YEM 704 VIE 862 VEN 548 VAN 860 UZB 858 URU 850 VIR 316 GUM 016 ASA 630 PUR 840 USA 660 AIA 136 CAY 060 BER
092 VGB 796 TCA 500 MSR 826 ENG 833 ENG 832 ENG 831 ENG 784 UAE 804 UKR 800 UGA 795 TKM 792 TUR 788 TUN 780 TRI 776 TGA 768 TOG 626 TLS
764 THA 834 TAN 762 TJK 158 TPE 760 SYR 756 SUI 752 SWE 748 SWZ 740 SUR 728 SSD 729 SDN 144 SRI 724 ESP 410 KOR 710 RSA 706 SOM 090 SOL
703 SVK 705 SVN 702 SGP 694 SLE 690 SEY 688 SRB 686 SEN 682 KSA 678 STP 674 SMR 882 SAM 670 VIN 662 LCA 659 SKN 646 RWA 643 RUS 642 ROU
634 QAT 620 POR 616 POL 608 PHI 604 PER 600 PAR 598 PNG 591 PAN 586 PAK 512 OMA 578 NOR 408 PRK 566 NGA 562 NIG 558 NCA 554 NZL 184 COK
528 NED 533 ARU 531 CUW 524 NEP 516 NAM 508 MOZ 504 MAR 499 MNE 496 MNG 498 MDA 484 MEX 480 MRI 478 MTN 470 MLT 466 MLI 462 MDV
458 MAS 454 MWI 450 MAD 807 MKD 442 LUX 440 LTU 438 LIE 434 LBY 430 LBR 426 LES 422 LBN 428 LVA 418 LAO 417 KGZ 414 KUW 404 KEN 398 KAZ
400 JOR 392 JPN 388 JAM 380 ITA 376 ISR 275 PLE 372 IRL 368 IRQ 364 IRN 360 IDN 356 IND 352 ISL 348 HUN 340 HON 332 HAI 328 GUY 624 GNB
324 GUI 320 GUA 308 GRN 300 GRE 288 GHA 276 GER 268 GEO 270 GAM 266 GAB 250 FRA 258 TAH 540 NCL 248 FIN 246 FIN 242 FIJ 231 ETH 233 EST
232 ERI 226 EQG 222 SLV 818 EGY 218 ECU 214 DOM 212 DMA 262 DJI 304 DEN 234 FRO 208 DEN 203 CZE 196 CYP 192 CUB 191 CRO 384 CIV 188 CRC
180 COD 178 CGO 174 COM 170 COL 156 CHN 446 MAC 344 HKG 152 CHI 148 CHA 140 CTA 132 CPV 124 CAN 120 CMR 116 CAM 104 MYA 108 BDI 854 BFA
100 BUL 096 BRU 076 BRA 072 BOT 070 BIH 068 BOL 064 BHU 204 BEN 084 BLZ 056 BEL 112 BLR 052 BRB 050 BAN 048 BHR 044 BAH 031 AZE 040 AUT
036 AUS 051 ARM 032 ARG 028 ATG 024 ANG 020 AND 012 ALG 008 ALB 004 AFG'''.split()
cod=dict(zip(COD[::2],COD[1::2]))
nome={'Kosovo':'KOS','N. Cyprus':'CYP','Somaliland':'SOM'}
def main():
    t,arcs=topo(sys.argv[1]+'/countries-50m.json')
    im=Image.new('L',(W*S,H*S),0); d=ImageDraw.Draw(im)
    px=lambda p,s:((p[0]+s+180)/360*W*S,(LAT0-p[1])/(LAT0-LAT1)*H*S)
    lista=['']
    gs=t['objects']['countries']['geometries']
    # Os enclaves por último, para o buraco do país grande não ficar por cima deles.
    def area(g): return -sum(len(p[0]) for p in polys(g))
    for g in sorted(gs,key=area):
        c=cod.get(g.get('id')) or nome.get(g['properties']['name'])
        if c is None: continue
        if c not in lista: lista.append(c)
        k=lista.index(c)
        for p in polys(g):
            r=[ring(arcs,x) for x in p]
            for s in (-360,0,360):
                d.polygon([px(q,s) for q in r[0]],fill=k)
    a=np.asarray(im)[S//2::S,S//2::S]
    # O índice transborda uns pixels para o mar: a costa do desenho é que corta a tinta.
    far,ix=edt(a==0,return_indices=True)
    out=np.where(far<=5,a[ix[0],ix[1]],0).astype(np.uint8)
    Image.fromarray(out,'L').save(sys.argv[2],optimize=True)
    json.dump(lista,open(sys.argv[3],'w'))
    print(len(lista)-1,'países')
if __name__=='__main__': main()
