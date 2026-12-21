package com.finsight.finsight

/** Conservative filter for notifications. The in-app parser remains the ledger authority. */
object ExpenseSmsSignal {
    private val headers = setOf(
        "HDFCBK", "HDFCBN", "SBIUPI", "SBIINB", "ATMSBI", "SBIPSG", "CBSSBI", "SBICRD",
        "ICICIB", "ICICIT", "AXISBK", "AXISMR", "KOTAKB", "PNBSMS", "BOIIND", "BOBTXN",
        "BOBSMS", "CANBNK", "UNIONB", "IDFCFB", "INDUSB", "YESBNK", "FEDBNK", "AUBANK",
        "PAYTMB", "AIRBNK", "RBLBNK", "CENTBK", "SCBANK", "HSBCIN", "CITIBK", "AMEXIN"
    )
    private val completed = Regex("""\b(?:debited|spent|money sent|paid|withdrawn|used for)\b""", RegexOption.IGNORE_CASE)
    private val currency = Regex("""(?:\b(?:INR|RS\b)\.?|₹)\s*[0-9]""", RegexOption.IGNORE_CASE)
    private val verbAmount = Regex("""\bdebited\s+(?:by|for|with)\s+[0-9]""", RegexOption.IGNORE_CASE)
    private val excluded = Regex(
        """\b(?:otp|one[ -]time password|failed|declined|unsuccessful|pending|reversed|reversal|refunded|will be debited|scheduled|verification code)\b""",
        RegexOption.IGNORE_CASE
    )

    fun matches(sender: String, body: String): Boolean {
        val parts = sender.trim().uppercase().split('-')
        if (parts.size > 1 && parts.last() == "P") return false
        val header = parts.lastOrNull { it.length == 6 }
        return header in headers && (currency.containsMatchIn(body) || verbAmount.containsMatchIn(body)) &&
            completed.containsMatchIn(body) && !excluded.containsMatchIn(body)
    }
}
