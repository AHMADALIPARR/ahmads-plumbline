import java.io.*;
import java.math.BigInteger;
public class TemporalOracle {
  static final int N=1021;
  static final BigInteger M=BigInteger.ONE.shiftLeft(170).subtract(BigInteger.ONE);
  static final BigInteger MASK=BigInteger.ONE.shiftLeft(N).subtract(BigInteger.ONE);
  static BigInteger rotate(BigInteger s,int k) {
    if (k==0) return s;
    return s.shiftLeft(k).and(MASK).or(s.shiftRight(N-k));
  }
  public static void main(String[] args) throws Exception {
    var r=new BufferedReader(new InputStreamReader(System.in));
    var e=new BigInteger(r.readLine(),2);
    var s=new BigInteger(new StringBuilder(r.readLine()).reverse().toString(),2);
    if (args.length==1 && args[0].equals("reduce") && e.signum()>0)
      e=e.subtract(BigInteger.ONE).mod(M).add(BigInteger.ONE);
    int k=1;
    for(int i=0;i<e.bitLength();i++) {
      if(e.testBit(i)) s=rotate(s,k).xor(rotate(s,N-k));
      k=(2*k)%N;
    }
    var out=new StringBuilder();
    for(int i=0;i<N;i++) out.append(s.testBit(i)?'1':'0');
    System.out.println(out);
  }
}
