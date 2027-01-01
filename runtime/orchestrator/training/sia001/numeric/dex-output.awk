# SPDX-License-Identifier: AGPL-3.0-only OR LicenseRef-SnapKitty-Opaque-1.0
/^> / {
 n++
 if(n==1){
  s=substr($0,3);gsub(/[][ ,]+/," ",s);sub(/^ /,"",s);sub(/ $/,"",s)
  len=split(s,v," ");if(len!=450)exit 1
  for(i=1;i<=225;i++)printf "%d\t%d\t%s\t%s\n",int((i-1)/15)+1,(i-1)%15+1,v[2*i-1],v[2*i]
 }else print substr($0,3)>joint
}
END{if(n!=4)exit 1}
