package info.schmoldt.matkit

import okhttp3.HttpUrl
import okhttp3.HttpUrl.Companion.toHttpUrlOrNull

/** The address of a Mat app as a person types it ("photo.example.com", "http://10.0.0.5:4830/"); the counterpart of MatKit's `MatServer` in Swift. */
object MatServer {
    /** Null when the text is no address of a server. Without a scheme it is https; what a browser adds (`?returnUrl=…`, `#…`) goes, the path stays. */
    fun normalize(text: String): HttpUrl? {
        var value = text.trim().substringBefore('?').substringBefore('#')
        if (value.isEmpty() || value.any(Char::isWhitespace)) return null
        if ("://" !in value) value = "https://$value"
        return value.trimEnd('/').toHttpUrlOrNull()
    }

    /** Capital letters of the host, the usual port and a slash at the end make no other server of it. */
    fun same(a: HttpUrl, b: HttpUrl): Boolean =
        a.scheme == b.scheme && a.host == b.host && a.port == b.port && a.encodedPath.trimEnd('/') == b.encodedPath.trimEnd('/')

    /** The address as it is shown: without https:// and the slash at the end. */
    fun display(url: String): String = url.removePrefix("https://").trimEnd('/')

    /** http is allowed in the own network only: the key of the device would go through the internet as it is. */
    fun allowsPlainHttp(host: String): Boolean {
        val name = host.trim('[', ']').lowercase()
        if (':' in name) return name == "::1" || listOf("fe8", "fe9", "fea", "feb", "fc", "fd").any(name::startsWith)
        val parts = name.split('.')
        val numbers = parts.mapNotNull { it.toIntOrNull()?.takeIf { n -> n in 0..255 } }
        if (parts.size != 4 || numbers.size != 4) return parts.size == 1 || name.endsWith(".local")
        return when (numbers[0]) {
            10, 127 -> true
            192 -> numbers[1] == 168
            169 -> numbers[1] == 254
            172 -> numbers[1] in 16..31
            100 -> numbers[1] in 64..127
            else -> false
        }
    }

    fun mayConnect(url: HttpUrl): Boolean = url.isHttps || allowsPlainHttp(url.host)

    /** The addresses to try: as typed, and – copied from the browser with a page (`/Login`) – the root of the server. */
    fun candidates(url: HttpUrl): List<HttpUrl> =
        if (url.encodedPath.trimEnd('/').isEmpty()) listOf(url) else listOf(url, url.newBuilder().encodedPath("/").build())
}
