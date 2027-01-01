# SPDX-License-Identifier: LicenseRef-Sovereign-Leviathan-SL-AGPL3-001
# Deterministic fixture construction, no score or route computation.
BEGIN{
 OFS="\t"
 for(i=0;i<512;i++){
  id=sprintf("F%04d",i);mode=(i%4==0?"paths":"vector")
  for(j=0;j<5;j++){
   name=sprintf("Backend_%d",j)
   elig=(i%31==0?0:((i+j)%7!=0?1:0))
   a=(i*7+j*3)%17-8;b=(i*11+j*5)%19-9;c=(i*13+j*7)%23-11;d=(i*17+j*11)%29-14
   if(i%13==0){a=0;b=0;c=0;d=0}
   if(i%17==0){a=3;b=-2;c=1;d=0}
   print id,mode,name,elig,a "/17",b "/19",c "/23",d "/29"
   if(mode=="paths") print id,mode,name,elig,-a "/17",-b "/19",-c "/23",-d "/29"
  }
 }
 print "PELL","vector","Pell",1,"-665857","470832","0","0"
 print "PELL","vector","rational",1,"1/1000000","0","0","0"
 print "PHASE","vector","Dex",1,"1","0","0","0"
 print "PHASE","vector","Fortran",1,"0","1/2","0","1/2"
 print "PHASE","vector","Blocked",0,"999","0","0","0"
 print "CANCEL","paths","Dex",1,"1","1/3","1/7","-1/2"
 print "CANCEL","paths","Dex",1,"-1","-1/3","-1/7","1/2"
 print "CANCEL","paths","Fortran",1,"1/9","0","0","0"
}
