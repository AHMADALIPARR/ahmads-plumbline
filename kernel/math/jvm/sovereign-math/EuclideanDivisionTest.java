// JVM-MATH-001: independent arithmetic and half-open bin controls.
import java.math.BigInteger;
import java.util.Random;

public final class EuclideanDivisionTest {
    private static void check(boolean ok) {
        if (!ok) throw new AssertionError();
    }
    private static void pair(BigInteger n, BigInteger d) {
        var p = EuclideanDivision.divide(n, d);
        check(p.r().signum() >= 0 && p.r().compareTo(d.abs()) < 0);
        check(p.q().multiply(d).add(p.r()).equals(n));
        // Independent oracle: positive-modulus BigInteger.mod then exact quotient.
        BigInteger r = n.mod(d.abs());
        check(p.r().equals(r) && p.q().equals(n.subtract(r).divide(d)));
    }
    private static BigInteger b(long x) { return BigInteger.valueOf(x); }
    public static void main(String[] args) {
        int small = 0, edge = 0, random = 0, bins = 0, rejects = 0;
        for (long n = -128; n <= 127; n++)
            for (long d = -128; d <= 127; d++)
                if (d != 0) { pair(b(n), b(d)); small++; }
        long[] limits = {Long.MIN_VALUE, Long.MIN_VALUE+1, Integer.MIN_VALUE,
            -2,-1,0,1,2,Integer.MAX_VALUE,Long.MAX_VALUE-1,Long.MAX_VALUE};
        for (long n : limits) for (long d : limits)
            if (d != 0) { pair(b(n), b(d)); edge++; }
        Random rng = new Random(20270102L);
        for (int i=0; i<4096; i++) {
            BigInteger n = new BigInteger(512, rng);
            BigInteger d = new BigInteger(256, rng).add(BigInteger.ONE);
            pair(i%2==0?n:n.negate(), i%3==0?d.negate():d); random++;
        }
        for (long x=-100; x<=100; x++) for (long w=1; w<=16; w++) {
            check(EuclideanDivision.bin(b(x),b(7),b(w)).equals(b(Math.floorDiv(x-7,w)))); bins++;
        }
        check(EuclideanDivision.bin(b(Long.MAX_VALUE),b(Long.MIN_VALUE),b(1))
            .equals(BigInteger.ONE.shiftLeft(64).subtract(BigInteger.ONE))); bins++;
        try { EuclideanDivision.divide(1,0); throw new AssertionError(); }
        catch (ArithmeticException expected) { rejects++; }
        for (int w : new int[]{0,-1}) {
            try { EuclideanDivision.bin(b(0),b(0),b(w)); throw new AssertionError(); }
            catch (ArithmeticException expected) { rejects++; }
        }
        System.out.printf("small=%d edge=%d random=%d bins=%d rejects=%d%n",small,edge,random,bins,rejects);
    }
}
