/* SPDX-License-Identifier: LicenseRef-Sovereign-Leviathan-SL-AGPL3-001 */
#include "narray.h"
#include <limits.h>
#include <string.h>
int so_checked_add(int64_t a,int64_t b,int64_t *out){
    if(!out||(b>0&&a>INT64_MAX-b)||(b<0&&a<INT64_MIN-b))return 0;
    *out=a+b;return 1;
}
static int sub(int64_t a,int64_t b,int64_t *out){
    if((b>0&&a<INT64_MIN+b)||(b<0&&a>INT64_MAX+b))return 0;
    *out=a-b;return 1;
}
static int binary(const so_narray *a,const so_narray *b,so_narray *out,unsigned op){
    so_narray tmp;unsigned i,j;int64_t p;
    if(!a||!b||!out)return 0;
    for(i=0;i<SO_MAX_AGENTS;i++)for(j=0;j<SO_MAX_TASKS;j++){
        int64_t x=a->cell[i][j],y=b->cell[i][j];
        if(op==1){if(!sub(x,y,&tmp.cell[i][j]))return 0;}
        else {
            if(!so_fixed_mul(x,y,&p))return 0;
            if(op==2){if(!so_checked_add(p,x,&tmp.cell[i][j]))return 0;}
            else tmp.cell[i][j]=p;
        }
    }
    *out=tmp;return 1;
}
int so_n_product(const so_narray *a,const so_narray *b,so_narray *out){return binary(a,b,out,0);}
int so_n_difference(const so_narray *a,const so_narray *b,so_narray *out){return binary(a,b,out,1);}
int so_n_composition(const so_narray *a,const so_narray *b,so_narray *out){return binary(a,b,out,2);}
int so_n_transform(const so_narray *a,int64_t scale,int64_t bias,so_narray *out){
    so_narray tmp;unsigned i,j;int64_t x;if(!a||!out)return 0;
    for(i=0;i<SO_MAX_AGENTS;i++)for(j=0;j<SO_MAX_TASKS;j++)
        if(!so_fixed_mul(a->cell[i][j],scale,&x)||!so_checked_add(x,bias,&tmp.cell[i][j]))return 0;
    *out=tmp;return 1;
}
int so_n_partition(const so_narray *a,const uint8_t owner[SO_MAX_TASKS],so_narray regions[4]){
    so_narray tmp[4];unsigned i,j;if(!a||!owner||!regions)return 0;
    for(j=0;j<SO_MAX_TASKS;j++)if(owner[j]>=4)return 0;
    memset(tmp,0,sizeof tmp);
    for(i=0;i<SO_MAX_AGENTS;i++)for(j=0;j<SO_MAX_TASKS;j++)tmp[owner[j]].cell[i][j]=a->cell[i][j];
    memcpy(regions,tmp,sizeof tmp);return 1;
}
int so_n_closure(const so_narray regions[4],so_narray *out){
    so_narray tmp;unsigned i,j,k;int64_t x;if(!regions||!out)return 0;
    for(i=0;i<SO_MAX_AGENTS;i++)for(j=0;j<SO_MAX_TASKS;j++){
        x=0;for(k=0;k<4;k++)if(!so_checked_add(x,regions[k].cell[i][j],&x))return 0;
        tmp.cell[i][j]=x;
    }
    *out=tmp;return 1;
}
int so_n_invariant(const so_narray *a,int64_t *total){
    int64_t x=0;unsigned i,j;if(!a||!total)return 0;
    for(i=0;i<SO_MAX_AGENTS;i++)for(j=0;j<SO_MAX_TASKS;j++)if(!so_checked_add(x,a->cell[i][j],&x))return 0;
    *total=x;return 1;
}
