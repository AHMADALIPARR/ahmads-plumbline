#include "sha256.h"
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
int main(int argc,char **argv) {
    if(argc!=2&&argc!=3)return 2;
    FILE *f=fopen(argv[1],"rb");if(!f)return 2;
    unsigned char *buf=malloc(1048577),hash[32];if(!buf){fclose(f);return 2;}
    size_t n=fread(buf,1,1048577,f);
    if(ferror(f)||n>1048576){free(buf);fclose(f);return 2;}
    fclose(f); so_sha256(buf,n,hash);free(buf);
    char hex[65];for(unsigned i=0;i<32;i++)snprintf(hex+2*i,3,"%02x",hash[i]);
    if(argc==3)return strcmp(hex,argv[2])!=0;
    puts(hex);return 0;
}
