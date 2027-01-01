# SPDX-License-Identifier: AGPL-3.0-only
# File 1 reference; file 2 candidate; fail on missing fields/rows/nonfinite.
function abs(x){return x<0?-x:x}
function numeric(s){return s~/^-?[0-9]+([.][0-9]*)?([eE][+-]?[0-9]+)?$/}
BEGIN{if(fs=="comma")FS=",";else FS="\t"; max=0; rel=0;n=0}
NR==FNR {
 cols[FNR]=NF
 for(i=1;i<=NF;i++)ref[FNR,i]=$i
 m++
 next
}
{
 if(FNR>m||NF!=cols[FNR])exit 1
 for(i=1;i<=NF;i++){
  x=ref[FNR,i]
  gsub(/^[[:space:]]+|[[:space:]]+$/,"",x);gsub(/^[[:space:]]+|[[:space:]]+$/,"",$i)
  if(i<=keys){if(x!=$i)exit 1;continue}
  if(!numeric(x)||!numeric($i))exit 1
  d=abs((x+0)-($i+0)); scale=abs(x+0)
  if(scale<1)scale=1
  if(d>tol*scale){print "mismatch",FNR,i,x,$i,d >"/dev/stderr";exit 1}
  if(d>max)max=d
  if(d/scale>rel)rel=d/scale
  n++
 }
}
END {if(FNR!=m||n==0)exit 1;printf "%d\t%.17g\t%.17g\n",n,max,rel}
