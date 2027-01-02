/* SPDX-License-Identifier: LicenseRef-Sovereign-Leviathan-SL-AGPL3-001 */
#include <stdio.h>
int main(void) {
    for(int n=0;n<59049;n++) {
        int b=n-29524,x=b,p=1,r=0;
        for(int j=0;j<10;j++) {
            int d=x%3; x/=3;
            if(d==2){d=-1;x++;}
            if(d==-2){d=1;x--;}
            r+=(d+1)*p;p*=3;
        }
        if(x!=0||r!=n)return 1;
        printf("%d %d\n",r,b);
    }
    return 0;
}
