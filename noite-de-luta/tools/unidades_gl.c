// Faz o Godot rodar no Linux como se a placa tivesse 16 texturas por ponto, igual à maioria dos celulares, e lista em que
// unidade cada textura foi parar. Foi assim que a pele preta da 4.63 apareceu antes de chegar a um aparelho.
//   gcc -shared -fPIC -O1 -o /tmp/unidades.so tools/unidades_gl.c -ldl
//   LD_PRELOAD=/tmp/unidades.so UNIDADES=16 UNID_LOG=1 tools/bancada_viva.sh sobe 480 --sementes=2:3 --qualidade=2
// A mesma luta com e sem a linha de cima tem de sair igual. O limite de cada material é conferido por
// tools/texture_units_test.gd, sem precisar disto.
#define _GNU_SOURCE
#include <dlfcn.h>
#include <string.h>
#include <stdio.h>
#include <stdlib.h>
typedef void (*F)(void);
typedef void* (*DL)(void*, const char*);
static void (*real_get)(unsigned, int*);
static int (*real_loc)(unsigned, const char*);
static void (*real_u1i)(int,int);
static void (*real_u1iv)(int,int,const int*);
static void (*real_draw)(unsigned,int,unsigned,const void*);
static unsigned (*real_err)(void);
static char names[4096][64];
static char seen[512][80]; static int ns;
static int lim(void){ const char* e=getenv("UNIDADES"); return e?atoi(e):16; }
static void my_get(unsigned p, int* v){ real_get(p, v); if(p==0x8872){ fprintf(stderr,"[unid] MAX_TEXTURE_IMAGE_UNITS %d -> %d\n", *v, lim()); *v=lim(); } }
static int my_loc(unsigned pr, const char* n){ int l=real_loc(pr,n); if(l>=0&&l<4096) { strncpy(names[l],n,63); } return l; }
static void my_u1i(int l,int v){ if(l>=0&&l<4096&&names[l][0]){ char b[80]; snprintf(b,80,"%s=%d",names[l],v); int i; for(i=0;i<ns;i++) if(!strcmp(seen[i],b)) break; if(i==ns&&ns<512){ strcpy(seen[ns++],b); fprintf(stderr,"[unid] %s\n",b);} } real_u1i(l,v); }
static void my_u1iv(int l,int c,const int* v){ if(l>=0&&l<4096&&names[l][0]&&c==1){ char b[80]; snprintf(b,80,"iv %s=%d",names[l],v[0]); int i; for(i=0;i<ns;i++) if(!strcmp(seen[i],b)) break; if(i==ns&&ns<512){ strcpy(seen[ns++],b); fprintf(stderr,"[unid] %s\n",b);} } real_u1iv(l,c,v); }
static F (*real_gp)(const unsigned char*);
static F (*real_gpa)(const unsigned char*);
static F pick(const unsigned char* n, F f){ const char* s=(const char*)n;
 if(!strcmp(s,"glGetIntegerv")){ real_get=(void(*)(unsigned,int*))f; return (F)my_get;}
 if(!strcmp(s,"glGetUniformLocation")&&getenv("UNID_LOG")){ real_loc=(int(*)(unsigned,const char*))f; return (F)my_loc;}
 if(!strcmp(s,"glUniform1i")&&getenv("UNID_LOG")){ real_u1i=(void(*)(int,int))f; return (F)my_u1i;}
 if(!strcmp(s,"glUniform1iv")&&getenv("UNID_LOG")){ real_u1iv=(void(*)(int,int,const int*))f; return (F)my_u1iv;}
 return f; }
static F gp(const unsigned char* n){ return pick(n, real_gp(n)); }
static F gpa(const unsigned char* n){ return pick(n, real_gpa(n)); }
static DL rd(void){ static DL r; if(!r){ r=(DL)dlvsym(RTLD_NEXT,"dlsym","GLIBC_2.2.5"); if(!r) r=(DL)dlvsym(RTLD_NEXT,"dlsym","GLIBC_2.34"); } return r; }
void* dlsym(void* h, const char* n){
  void* p = rd()(h,n);
  if(!p) return p;
  if(!strcmp(n,"glXGetProcAddressARB")){ real_gpa=(F(*)(const unsigned char*))p; return (void*)gpa; }
  if(!strcmp(n,"glXGetProcAddress")){ real_gp=(F(*)(const unsigned char*))p; return (void*)gp; }
  if(!strncmp(n,"gl",2)) return (void*)pick((const unsigned char*)n,(F)p);
  return p;
}
