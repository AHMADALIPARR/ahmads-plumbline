# Parse only actual Dex values, fail closed on unexpected rows or shapes.
BEGIN { FS="\t"; OFS="\t" }
FNR==NR {
  if (($4=="h-msb" || $4=="cx-msb-lsb" || $4=="bell-msb") ||
      ($4=="ghz-msb" && $5=="0")) {
    key=$4 ":" $5
    $8="0.000001"; $9="dex-f32-born-prob-basis-lsb-v1"
    reference[key]=$0
  }
  next
}
/^> / {
  n++; op=n<=4?"h-msb":n<=8?"cx-msb-lsb":n<=12?"bell-msb":"ghz-msb"
  input=n<=12?(n-1)%4:0; key=op ":" input; dim=(n<=12?4:8)
  if (!(key in reference) || seen[key]++) {bad=1;exit 1}
  x=$0; sub(/^> \[/,"",x); if (!sub(/\]$/,"",x)) {bad=1; exit 1}
  gsub(/ /,"",x); sz=split(x,v,",")
  if(sz!=dim) {bad=1;exit 1}
  split(reference[key],fields,"\t"); split(fields[6],expect,","); vals=""
  for(i=1;i<=dim;i++) {
    if(v[i]!~/^-?[0-9]+(\.[0-9]*)?([eE][-+]?[0-9]+)?$/){bad=1;exit 1}
    delta=v[i]-expect[i]; if(delta<0)delta=-delta
    if(delta>0.000001){bad=1;exit 1}
    vals=vals (i>1?",":"") sprintf("%.12f",v[i])
  }
  print reference[key] >>ref
  print fields[1],dim,fields[3],op,input,vals,fields[7],fields[8],fields[9],"dex-native",digest >>cand
}
END {if(bad || n!=13)exit 1}
