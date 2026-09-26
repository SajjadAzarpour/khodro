package com.khodro.khodro

import android.content.Intent
import android.os.Bundle
import androidx.activity.ComponentActivity
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.MethodChannel
import ir.cafebazaar.poolakey.Connection
import ir.cafebazaar.poolakey.ConnectionState
import ir.cafebazaar.poolakey.Payment
import ir.cafebazaar.poolakey.config.PaymentConfiguration
import ir.cafebazaar.poolakey.config.SecurityCheck
import ir.cafebazaar.poolakey.entity.PurchaseInfo
import ir.cafebazaar.poolakey.request.PurchaseRequest

/**
 * Host side of the `khodro/billing` channel — Cafe Bazaar in-app billing over
 * Poolakey (the official Bazaar SDK), backed by the `poolakey-2.0.0` artifact
 * in `local-maven-repo/`.
 *
 * This exists instead of the `flutter_poolakey` plugin for the same reason as
 * the `khodro/links` / `khodro/prefs` channels (see MainActivity.kt): plugins
 * grow the Gradle dependency graph with pinned AGP versions this offline build
 * environment cannot resolve. The Dart surface mirrors the plugin's method
 * names so switching later, if ever needed, is mechanical.
 *
 * Poolakey 2.x launches the purchase UI through the androidx ActivityResult
 * API, which needs a ComponentActivity — but FlutterActivity extends plain
 * android.app.Activity, exactly the problem the official plugin solves with a
 * dedicated trampoline activity ([BazaarPaymentActivity], translucent, holds
 * no UI). Its launch parameters cannot ride the Intent (the Payment object is
 * not parcelable), so they live in [PaymentFlow] for the duration of one
 * purchase — same approach as the official plugin's companion object.
 *
 * Poolakey callbacks are wired through [PoolakeyBridge] (Java) because the
 * SDK's Kotlin callback DSL is uncallable from another module under K2; see
 * that file for the details.
 */
@Suppress("unused")
object BazaarBilling {

    private const val channelName = "khodro/billing"

    private var payment: Payment? = null
    private var connection: Connection? = null
    private var pendingConnect: MethodChannel.Result? = null

    /** Registers the channel; call from MainActivity.configureFlutterEngine. */
    fun register(messenger: BinaryMessenger, activity: android.app.Activity) {
        MethodChannel(messenger, channelName).setMethodCallHandler { call, result ->
            activity.runOnUiThread { handle(call.method, call.arguments, activity, result) }
        }
    }

    /** Drops the Bazaar service binding when the Flutter engine goes away. */
    fun shutdown() {
        pendingConnect = null
        try {
            connection?.disconnect()
        } catch (_: Exception) {
            // The process is tearing down; a failed unbind is harmless.
        }
        connection = null
        payment = null
    }

    private fun handle(
        method: String,
        arguments: Any?,
        activity: android.app.Activity,
        result: MethodChannel.Result,
    ) {
        when (method) {
            "connect" -> connect(activity, arguments as? Map<*, *>, result)
            "subscribe" -> subscribe(activity, arguments as? Map<*, *>, result)
            "getSubscribedProducts" -> query(result)
            "getSkuDetails" -> skuDetails(arguments as? Map<*, *>, result)
            "disconnect" -> {
                shutdown()
                result.success(null)
            }
            else -> result.notImplemented()
        }
    }

    private fun connect(
        activity: android.app.Activity,
        arguments: Map<*, *>?,
        result: MethodChannel.Result,
    ) {
        // A reconnect replaces any in-flight connect: the old pending result
        // would otherwise never complete and the Dart future would hang.
        pendingConnect?.error("CONNECT_SUPERSEDED", "a newer connect() started", null)
        pendingConnect = result

        val rsaKey = arguments?.get("rsaKey") as? String
        // A blank key (development) runs without signature verification; the
        // panel's Base64 key must be set before release.
        val securityCheck = if (rsaKey.isNullOrBlank()) {
            SecurityCheck.Disable
        } else {
            SecurityCheck.Enable(rsaKey)
        }
        val config = PaymentConfiguration(
            localSecurityCheck = securityCheck,
            shouldSupportSubscription = true,
        )
        val client = Payment(activity.applicationContext, config)
        payment = client

        // Poolakey's callbacks are receiver lambdas (`ConnectionCallback.() ->
        // Unit`): the callback arrives as `this`, which is what the bridge
        // binds through.
        connection = client.connect {
            PoolakeyBridge.bindConnection(
                this,
                { pendingConnect?.success(null); pendingConnect = null },
                { throwable ->
                    pendingConnect?.error(
                        "CONNECT_FAILED",
                        throwable.message ?: "connect failed",
                        null,
                    )
                    pendingConnect = null
                },
                {
                    // The next gateway call reconnects lazily; nothing to do.
                },
            )
        }
    }

    private fun subscribe(
        activity: android.app.Activity,
        arguments: Map<*, *>?,
        result: MethodChannel.Result,
    ) {
        val client = payment
        if (connection?.getState() != ConnectionState.Connected || client == null) {
            result.error("NOT_CONNECTED", "Bazaar billing is not connected", null)
            return
        }
        val productId = arguments?.get("productId") as? String
        if (productId.isNullOrBlank()) {
            result.error("BAD_ARGS", "productId required", null)
            return
        }
        PaymentFlow.begin(activity, client, productId, result)
    }

    private fun query(result: MethodChannel.Result) {
        val client = payment
        if (connection?.getState() != ConnectionState.Connected || client == null) {
            result.error("NOT_CONNECTED", "Bazaar billing is not connected", null)
            return
        }
        client.getSubscribedProducts {
            PoolakeyBridge.bindQuery(
                this,
                { purchases -> result.success(purchases.map { purchaseToMap(it) }) },
                { throwable ->
                    result.error("QUERY_FAILED", throwable.message ?: "query failed", null)
                },
            )
        }
    }

    private fun skuDetails(arguments: Map<*, *>?, result: MethodChannel.Result) {
        val client = payment
        if (connection?.getState() != ConnectionState.Connected || client == null) {
            result.error("NOT_CONNECTED", "Bazaar billing is not connected", null)
            return
        }
        val productId = arguments?.get("productId") as? String
        if (productId.isNullOrBlank()) {
            result.error("BAD_ARGS", "productId required", null)
            return
        }
        client.getSubscriptionSkuDetails(listOf(productId)) {
            PoolakeyBridge.bindSkuDetails(
                this,
                { details ->
                    val first = details.firstOrNull()
                    result.success(
                        if (first == null) null
                        else mapOf(
                            "sku" to first.sku,
                            "price" to first.price,
                            "title" to first.title,
                        ),
                    )
                },
                { throwable ->
                    result.error("SKU_DETAILS_FAILED", throwable.message ?: "failed", null)
                },
            )
        }
    }

    private fun purchaseToMap(info: PurchaseInfo) = mapOf(
        "productId" to info.productId,
        "purchaseToken" to info.purchaseToken,
        "purchaseTime" to info.purchaseTime,
        "purchaseState" to info.purchaseState.name,
    )
}

/**
 * Translucent trampoline that hosts exactly one Bazaar purchase flow; see
 * [BazaarBilling] for why it exists. The official plugin uses the same
 * static-holder pattern — the Payment object cannot cross the Intent.
 */
class BazaarPaymentActivity : ComponentActivity() {

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        val flow = PaymentFlow.active
        if (flow == null) {
            finish()
            return
        }
        flow.payment.subscribeProduct(
            activityResultRegistry,
            PurchaseRequest(productId = flow.productId),
        ) {
            PoolakeyBridge.bindPurchase(
                this,
                { info ->
                    flow.complete(
                        mapOf(
                            "productId" to info.productId,
                            "purchaseToken" to info.purchaseToken,
                            "purchaseTime" to info.purchaseTime,
                            "purchaseState" to info.purchaseState.name,
                        ),
                    )
                    finish()
                },
                {
                    flow.cancel()
                    finish()
                },
                { throwable ->
                    flow.fail("PURCHASE_FAILED", throwable.message ?: "purchase failed")
                    finish()
                },
                { throwable ->
                    flow.fail("FAILED_TO_BEGIN_FLOW", throwable.message ?: "could not start Bazaar")
                    finish()
                },
            )
        }
    }
}

/** One-purchase-at-a-time holder bridging MainActivity → BazaarPaymentActivity. */
private object PaymentFlow {
    var active: Flow? = null

    class Flow(
        val payment: Payment,
        val productId: String,
        private val result: MethodChannel.Result,
    ) {
        private var settled = false

        fun complete(purchase: Map<String, Any?>) = settle { result.success(purchase) }
        fun cancel() = settle { result.error("PURCHASE_CANCELLED", "canceled in Bazaar", null) }
        fun fail(code: String, message: String) = settle { result.error(code, message, null) }

        // The Result must be answered exactly once even if Poolakey fires two
        // branches (has not been observed, but a second answer would crash).
        private fun settle(answer: () -> Unit) {
            if (settled) return
            settled = true
            active = null
            runOnUiThreadCompat(answer)
        }
    }

    fun begin(activity: android.app.Activity, payment: Payment, productId: String, result: MethodChannel.Result) {
        active = Flow(payment, productId, result)
        activity.startActivity(Intent(activity, BazaarPaymentActivity::class.java))
    }

    // Result callbacks must land on the main thread; Poolakey delivers on its
    // own workers.
    private fun runOnUiThreadCompat(answer: () -> Unit) {
        android.os.Handler(android.os.Looper.getMainLooper()).post { answer() }
    }
}
