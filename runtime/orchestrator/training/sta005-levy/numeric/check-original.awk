# SPDX-License-Identifier: AGPL-3.0-only
# Compare the actual historical script's rounded display to full precision.
function abs(x){return x<0?-x:x}
BEGIN{FS="\t"}
NR==FNR{for(i=2;i<=7;i++)ref[$1,i-1]=$i;next}
/^== / {
 split($0,a," "); t=a[2]; if(t=="good") t="matched"; if(t=="bad")t="mismatch"
 if(!((t,1) in ref))exit 1
 tags++
}
/^QV mean /{
 split($0,a," "); if(abs(a[3]-ref[t,1])>0.0000500001)exit 1;n++; k=2
}
/^z\[/{
 text=$0; sub(/^.*\][[:space:]]*=[[:space:]]*/,"",text); split(text,a," "); v=a[1]
 # Default awk split with " " collapses whitespace.
 if(abs(v-ref[t,k])>0.005000001)exit 1;n++;k++
}
/^increment kurtosis/{
 split($0,a," "); if(abs(a[4]-ref[t,6])>0.000500001)exit 1;n++
}
/^KS vs N/ {ks++}
END{if(tags!=7||ks!=7||n!=42)exit 1;print n}
