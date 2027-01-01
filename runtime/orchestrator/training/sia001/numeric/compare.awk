# SPDX-License-Identifier: AGPL-3.0-only OR LicenseRef-SnapKitty-Opaque-1.0
function abs(x){return x<0?-x:x}
function numeric(s){return s~/^-?[0-9]+([.][0-9]*)?([eE][+-]?[0-9]+)?$/}
BEGIN{FS="\t"}
NR==FNR {nf[FNR]=NF;for(i=1;i<=NF;i++)ref[FNR,i]=$i;m++;next}
{
 if(FNR>m||NF!=nf[FNR])exit 1
 for(i=1;i<=NF;i++){
  x=ref[FNR,i]
  if(i<=keys){if(x!=$i)exit 1;continue}
  if(!numeric(x)||!numeric($i))exit 1
  d=abs(x-$i);scale=abs(x);if(scale<1)scale=1
  if(d>tol*scale)exit 1
  if(d>mx)mx=d;if(d/scale>rel)rel=d/scale;n++
 }
}
END{if(FNR!=m||n!=expected)exit 1;printf "%d\t%.17g\t%.17g\n",n,mx,rel}
