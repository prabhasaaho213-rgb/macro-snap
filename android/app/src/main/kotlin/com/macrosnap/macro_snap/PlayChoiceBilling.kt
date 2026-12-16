package com.macrosnap.macro_snap

import android.app.Activity
import com.android.billingclient.api.BillingClient
import com.android.billingclient.api.BillingClientStateListener
import com.android.billingclient.api.BillingFlowParams
import com.android.billingclient.api.BillingResult
import com.android.billingclient.api.PendingPurchasesParams
import com.android.billingclient.api.QueryProductDetailsParams
import com.android.billingclient.api.UserChoiceBillingListener
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.MethodChannel

/** Launches Google's choice screen. The external token is returned only to the
 * signed-in Dart flow, which sends it to the backend before Razorpay checkout. */
class PlayChoiceBilling(private val activity: Activity, messenger: BinaryMessenger) {
    private val channel = MethodChannel(messenger, "macrosnap/play_choice")
    private var client: BillingClient? = null
    private var pending: MethodChannel.Result? = null

    init {
        channel.setMethodCallHandler { call, result ->
            if (call.method != "launch") {
                result.notImplemented()
            } else {
                val product = call.argument<String>("product")
                val account = call.argument<String>("account")
                if (pending != null || product !in setOf("macrosnap_pro_monthly", "macrosnap_pro_yearly") ||
                    account == null || !account.matches(Regex("[a-f0-9]{64}"))) {
                    result.error("invalid", "Invalid or busy billing request", null)
                } else {
                    pending = result
                    launch(product!!, account)
                }
            }
        }
    }

    private fun finish(value: Map<String, String>) {
        val result = pending ?: return
        pending = null
        client?.endConnection()
        client = null
        result.success(value)
    }

    private fun launch(product: String, account: String) {
        try {
            val billing = BillingClient.newBuilder(activity)
                .setListener { response, purchases ->
                    if (response.responseCode == BillingClient.BillingResponseCode.OK) {
                        val purchase = purchases?.firstOrNull { product in it.products }
                        when {
                            purchase == null -> finish(mapOf("status" to "error"))
                            purchase.purchaseState == com.android.billingclient.api.Purchase.PurchaseState.PURCHASED ->
                                finish(mapOf("status" to "play", "token" to purchase.purchaseToken))
                            else -> finish(mapOf("status" to "pending"))
                        }
                    } else {
                        finish(mapOf("status" to if (response.responseCode == BillingClient.BillingResponseCode.USER_CANCELED) "cancelled" else "error"))
                    }
                }
                .enablePendingPurchases(PendingPurchasesParams.newBuilder().enableOneTimeProducts().build())
                .enableUserChoiceBilling(UserChoiceBillingListener { details ->
                    finish(mapOf("status" to "alternative", "token" to details.externalTransactionToken))
                })
                .build()
            client = billing
            billing.startConnection(object : BillingClientStateListener {
                override fun onBillingSetupFinished(result: BillingResult) {
                    if (result.responseCode != BillingClient.BillingResponseCode.OK) {
                        finish(mapOf("status" to "error"))
                        return
                    }
                    val query = QueryProductDetailsParams.newBuilder().setProductList(listOf(
                        QueryProductDetailsParams.Product.newBuilder()
                            .setProductId(product).setProductType(BillingClient.ProductType.SUBS).build()
                    )).build()
                    billing.queryProductDetailsAsync(query) { response, products ->
                        val details = products.productDetailsList.firstOrNull()
                        val periods = if (product.endsWith("yearly")) setOf("P1Y", "P12M") else setOf("P1M")
                        val offer = details?.subscriptionOfferDetails?.firstOrNull {
                            it.offerId == null && it.pricingPhases.pricingPhaseList.size == 1 &&
                                it.pricingPhases.pricingPhaseList.first().billingPeriod in periods
                        }
                        if (response.responseCode != BillingClient.BillingResponseCode.OK || details == null || offer == null) {
                            finish(mapOf("status" to "error"))
                        } else {
                            val item = BillingFlowParams.ProductDetailsParams.newBuilder()
                                .setProductDetails(details).setOfferToken(offer.offerToken).build()
                            val flow = BillingFlowParams.newBuilder().setProductDetailsParamsList(listOf(item))
                                .setObfuscatedAccountId(account).build()
                            val launched = billing.launchBillingFlow(activity, flow)
                            if (launched.responseCode != BillingClient.BillingResponseCode.OK) finish(mapOf("status" to "error"))
                        }
                    }
                }
                override fun onBillingServiceDisconnected() = finish(mapOf("status" to "error"))
            })
        } catch (_: Exception) {
            finish(mapOf("status" to "error"))
        }
    }

    fun close() {
        if (pending != null) finish(mapOf("status" to "cancelled"))
        client?.endConnection()
        client = null
        channel.setMethodCallHandler(null)
    }
}
