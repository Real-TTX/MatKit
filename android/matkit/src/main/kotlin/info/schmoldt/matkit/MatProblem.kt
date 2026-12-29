package info.schmoldt.matkit

import android.content.Context
import kotlinx.serialization.SerializationException
import java.io.IOException
import java.security.cert.CertificateException
import javax.net.ssl.SSLException

/** The sentence for a person: what happened and what to do, never a class name. */
fun Throwable.problemText(context: Context): String = when (this) {
    is MatApiError -> when {
        status == 401 -> context.getString(R.string.matkit_signed_out)
        status in listOf(502, 503, 504, 408, 429) && serverMessage == null -> context.getString(R.string.matkit_busy)
        status == 413 && serverMessage == null -> context.getString(R.string.matkit_too_large)
        serverMessage != null -> serverMessage
        status >= 500 -> context.getString(R.string.matkit_busy)
        else -> context.getString(R.string.matkit_refused, status)
    }
    is CodeExpired -> context.getString(R.string.matkit_code_expired)
    is OtherService, is SerializationException -> context.getString(R.string.matkit_other_service)
    is PlainHttpRefused -> context.getString(R.string.matkit_plain_http)
    is SSLException -> context.getString(if (generateSequence<Throwable>(this) { it.cause }.any { it is CertificateException }) R.string.matkit_certificate else R.string.matkit_no_encryption)
    is IOException -> context.getString(R.string.matkit_unreachable)
    else -> context.getString(R.string.matkit_failed)
}

val Throwable.needsSignIn: Boolean get() = this is MatApiError && status == 401

/** No server was reached: what was kept on the device is shown instead. */
val Throwable.isOffline: Boolean get() = this is IOException && (this !is MatApiError || status in listOf(502, 503, 504))
