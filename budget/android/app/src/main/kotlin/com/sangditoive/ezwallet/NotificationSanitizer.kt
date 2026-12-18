package com.sangditoive.ezwallet

/**
 * 0-Token Notification Sanitizer running inside Kotlin before anything touches disk.
 *
 * Security invariants (`kehoach.md` Phase 3):
 * 1. Immediately drops notifications containing OTP / verification codes / CVV / PIN.
 * 2. Redacts long account/card numbers (>= 8 digits) to `****XXXX`.
 */
object NotificationSanitizer {
    private val otpPatterns = listOf(
        Regex("\\botp\\b", RegexOption.IGNORE_CASE),
        Regex("smart\\s*otp", RegexOption.IGNORE_CASE),
        Regex("digital\\s*otp", RegexOption.IGNORE_CASE),
        Regex("m[aã]\\s*x[aá]c\\s*(th[uự]c|nh[aậ]n)", RegexOption.IGNORE_CASE),
        Regex("ma\\s*xac\\s*(thuc|nhan)", RegexOption.IGNORE_CASE),
        Regex("verification\\s*code", RegexOption.IGNORE_CASE),
        Regex("m[aã]\\s*k[ií]ch\\s*ho[aạ]t", RegexOption.IGNORE_CASE),
        Regex("\\bcvv\\b", RegexOption.IGNORE_CASE),
        Regex("kh[oô]ng\\s*chia\\s*s[eẻ]\\s*m[aã]", RegexOption.IGNORE_CASE)
    )

    // 12..20 digit card/account sequences not followed by a VNĐ currency suffix
    private val longAccountRegex =
        Regex("\\b(\\d{4})(\\d{4,12})(\\d{4})\\b(?!\\s*(?:VN[ĐD]|đ)\\b)", RegexOption.IGNORE_CASE)
    // 8..11 digit account numbers prefixed by TK/STK/Tai khoan/Card (never masks bare VNĐ amounts)
    private val prefixedAccountRegex =
        Regex("((?:TK|STK|T[aà]i\\s*kho[aả]n|S[oố]\\s*TK|th[eẻ]|card)\\s*:?\\s*)(\\d{4,})(\\d{4})\\b", RegexOption.IGNORE_CASE)

    fun containsSensitiveOtp(text: String): Boolean {
        if (text.isBlank()) return false
        return otpPatterns.any { it.containsMatchIn(text) }
    }

    fun sanitizeText(raw: String): String? {
        if (raw.isBlank()) return null
        if (containsSensitiveOtp(raw)) return null

        var sanitized = longAccountRegex.replace(raw) { match ->
            "****${match.groupValues[3]}"
        }
        sanitized = prefixedAccountRegex.replace(sanitized) { match ->
            "${match.groupValues[1]}****${match.groupValues[3]}"
        }
        return sanitized.trim()
    }
}
