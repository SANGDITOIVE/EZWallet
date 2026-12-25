package com.sangditoive.ezwallet.plugins

import android.util.Base64
import java.security.KeyFactory
import java.security.Signature
import java.security.spec.X509EncodedKeySpec

/**
 * Fail-closed ECDSA P-256 (SHA256withECDSA) verifier using Android JCA.
 * Used to verify the official EZWallet plugin registry and release signatures.
 */
object PluginSignatureVerifier {
    fun verifyEcdsaP256(
        publicKeySpkiBase64: String,
        payloadBytes: ByteArray,
        signatureDerBase64: String
    ): Boolean {
        return try {
            val cleanPub = publicKeySpkiBase64.trim()
            val cleanSig = signatureDerBase64.trim()
            if (cleanPub.isEmpty() || cleanSig.isEmpty() || payloadBytes.isEmpty()) {
                return false
            }
            val pubBytes = Base64.decode(cleanPub, Base64.DEFAULT)
            val sigBytes = Base64.decode(cleanSig, Base64.DEFAULT)
            val keySpec = X509EncodedKeySpec(pubBytes)
            val publicKey = KeyFactory.getInstance("EC").generatePublic(keySpec)
            val verifier = Signature.getInstance("SHA256withECDSA")
            verifier.initVerify(publicKey)
            verifier.update(payloadBytes)
            verifier.verify(sigBytes)
        } catch (_: Throwable) {
            false
        }
    }
}
