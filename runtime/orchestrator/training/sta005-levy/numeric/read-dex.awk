# SPDX-License-Identifier: AGPL-3.0-only
# Extract only actual compiler result records. Reject malformed/extra data.
BEGIN {OFS="\t"; split("brownian drift variance matched mismatch",tag," "); count=0}
/^> / {
 count++
 line=substr($0,3); gsub(/[][ ,]+/," ",line); sub(/^ /,"",line); sub(/ $/,"",line)
 len=split(line,a," ")
 for(i=1;i<=len;i++)if(a[i]!~/^-?[0-9]+([.][0-9]*)?([eE][+-]?[0-9]+)?$/)exit 1
 if(count<=15){
  t=int((count-1)/3)+1; kind=(count-1)%3
  if(kind==0){
   if(len!=n*6)exit 1
   for(i=1;i<=len;i++)v[i]=a[i]
  }else if(kind==1){
   if(len!=n*k)exit 1
   for(i=1;i<=n;i++){
    line=tag[t] OFS i
    for(j=1;j<=6;j++)line=line OFS v[(i-1)*6+j]
    for(j=1;j<=k;j++)line=line OFS a[(i-1)*k+j]
    print line > paths
   }
  }else{
   if(len!=6)exit 1
   line=tag[t];for(i=1;i<=6;i++)line=line OFS a[i]
   print line > summary
  }
 }else{
  if(count>18||len!=n*k)exit 1
  fname=(count==16?matched:(count==17?mismatch:dy))
  for(i=1;i<=n;i++){
   line=a[(i-1)*k+1]
   for(j=2;j<=k;j++)line=line "," a[(i-1)*k+j]
   print line > fname
  }
 }
}
END {if(count!=18)exit 1}
