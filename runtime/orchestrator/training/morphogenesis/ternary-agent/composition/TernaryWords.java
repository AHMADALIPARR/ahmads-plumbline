// SPDX-License-Identifier: LicenseRef-Sovereign-Leviathan-SL-AGPL3-001
import java.math.BigInteger;
final class TernaryWords {
    public static void main(String[] args) {
        var three=BigInteger.valueOf(3);
        for(int n=0;n<59049;n++) {
            BigInteger q=BigInteger.valueOf(n);
            int sum=0,power=1;
            for(int i=0;i<10;i++) {
                var pair=EuclideanDivision.divide(q,three);
                int digit=pair.r().intValueExact();
                if(digit<0||digit>2) throw new AssertionError("invalid trit");
                sum+=(digit-1)*power;
                power*=3;
                q=pair.q();
            }
            if(q.signum()!=0||sum!=n-29524) throw new AssertionError("roundtrip");
            System.out.printf("%d %d%n",n,sum);
        }
    }
}
