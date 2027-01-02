#include <HsFFI.h>
extern int fortran_main(int,char**);
int main(int argc,char **argv){hs_init(&argc,&argv);int result=fortran_main(argc,argv);hs_exit();return result;}
