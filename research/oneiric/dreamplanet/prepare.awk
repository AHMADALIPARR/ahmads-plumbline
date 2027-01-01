# SPDX-License-Identifier: LicenseRef-Sovereign-Leviathan-SL-AGPL3-001
# Select eight fixed trajectory fixtures, not a new evolution implementation.
BEGIN{
 FS=OFS="\t";
 w[0]=5;s[0]=4;w[1]=5;s[1]=9;
 w[2]=7;s[2]=8;w[3]=7;s[3]=17;w[4]=7;s[4]=42;w[5]=7;s[5]=85;
 w[6]=8;s[6]=16;w[7]=8;s[7]=129;
 for(i=0;i<8;i++)ids[w[i] SUBSEP s[i]]=i
}
/^REPLAY\t/ && ($2 SUBSEP $3) in ids && $4<=12 {
 i=ids[$2 SUBSEP $3]; k=$4+0;
 if(length($5)!=$2||$5~/[^01]/||seen[i,k]++)exit 1
 states[i,k]=$5
}
END{
 for(i=0;i<8;i++){
  trace="";
  for(k=0;k<=12;k++){if(!seen[i,k])exit 1;trace=trace states[i,k]}
  printf "%d\t%d\t%d\t%s\n",i,w[i],s[i],trace
 }
}
