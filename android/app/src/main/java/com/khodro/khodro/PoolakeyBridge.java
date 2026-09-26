package com.khodro.khodro;

import ir.cafebazaar.poolakey.callback.ConnectionCallback;
import ir.cafebazaar.poolakey.callback.GetSkuDetailsCallback;
import ir.cafebazaar.poolakey.callback.PurchaseCallback;
import ir.cafebazaar.poolakey.callback.PurchaseQueryCallback;
import ir.cafebazaar.poolakey.entity.PurchaseInfo;
import ir.cafebazaar.poolakey.entity.SkuDetails;
import java.util.List;
import kotlin.Unit;
import kotlin.jvm.functions.Function0;
import kotlin.jvm.functions.Function1;

/**
 * Java bridge over Poolakey's callback DSL.
 *
 * Why this exists: Poolakey (2.0.0 and 2.2.0 alike) declares each callback
 * hook twice — an {@code internal var connectionSucceed} plus a public
 * {@code fun connectionSucceed(block)} with the same name. Kotlin 2.x (K2)
 * resolves the bare name to the inaccessible internal property and reports
 * "unresolved reference" from another module; the official flutter_poolakey
 * plugin only builds because it compiles with an older Kotlin frontend.
 * Java resolution goes straight to the public JVM method, so this bridge
 * wires Kotlin lambdas through with no reflection and no SDK version games.
 */
public final class PoolakeyBridge {

    private PoolakeyBridge() {
    }

    /** Kotlin-friendly Java functional interfaces (SAM-convertible). */
    public interface Fn0 {
        void run();
    }

    public interface Fn1<A> {
        void accept(A value);
    }

    private static <R> Function0<R> fn0(Fn0 body) {
        return () -> {
            body.run();
            return null;
        };
    }

    private static <A, R> Function1<A, R> fn1(Fn1<A> body) {
        return value -> {
            body.accept(value);
            return null;
        };
    }

    public static void bindConnection(
            ConnectionCallback callback,
            Fn0 succeed,
            Fn1<Throwable> failed,
            Fn0 disconnected) {
        callback.connectionSucceed(fn0(succeed));
        callback.connectionFailed(fn1(failed));
        callback.disconnected(fn0(disconnected));
    }

    public static void bindPurchase(
            PurchaseCallback callback,
            Fn1<PurchaseInfo> succeed,
            Fn0 canceled,
            Fn1<Throwable> failed,
            Fn1<Throwable> failedToBegin) {
        callback.purchaseSucceed(fn1(succeed));
        callback.purchaseCanceled(fn0(canceled));
        callback.purchaseFailed(fn1(failed));
        callback.failedToBeginFlow(fn1(failedToBegin));
    }

    public static void bindQuery(
            PurchaseQueryCallback callback,
            Fn1<List<PurchaseInfo>> succeed,
            Fn1<Throwable> failed) {
        callback.querySucceed(fn1(succeed));
        callback.queryFailed(fn1(failed));
    }

    public static void bindSkuDetails(
            GetSkuDetailsCallback callback,
            Fn1<List<SkuDetails>> succeed,
            Fn1<Throwable> failed) {
        callback.getSkuDetailsSucceed(fn1(succeed));
        callback.getSkuDetailsFailed(fn1(failed));
    }
}
