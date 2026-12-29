package info.schmoldt.matkit

import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.suspendCancellableCoroutine
import kotlinx.coroutines.withContext
import kotlinx.serialization.json.Json
import kotlinx.serialization.json.JsonArray
import kotlinx.serialization.json.JsonElement
import kotlinx.serialization.json.JsonObject
import kotlinx.serialization.json.JsonPrimitive
import kotlinx.serialization.json.contentOrNull
import okhttp3.Call
import okhttp3.Callback
import okhttp3.HttpUrl
import okhttp3.Interceptor
import okhttp3.MediaType.Companion.toMediaType
import okhttp3.OkHttpClient
import okhttp3.Request
import okhttp3.RequestBody
import okhttp3.RequestBody.Companion.toRequestBody
import okhttp3.Response
import java.io.IOException
import java.util.Locale
import java.util.concurrent.TimeUnit
import kotlin.coroutines.resume
import kotlin.coroutines.resumeWithException

/** An error of a Mat API: `{ "message", "field" }` (MatPhoto) or `{ "errors": { "<field>": "<message>" } }` (MatPaper). */
class MatApiError(val status: Int, val serverMessage: String?, val field: String? = null) : IOException(serverMessage ?: "HTTP $status") {
    companion object {
        fun from(status: Int, body: String): MatApiError {
            val json = runCatching { matJson.parseToJsonElement(body) as? JsonObject }.getOrNull() ?: return MatApiError(status, null)
            json["message"].text()?.let { return MatApiError(status, it, json["field"].text()) }
            val first = (json["errors"] as? JsonObject)?.entries?.sortedBy { it.key }?.firstNotNullOfOrNull { (key, value) ->
                ((value as? JsonArray)?.firstOrNull() ?: value).text()?.let { key to it }
            }
            return MatApiError(status, first?.second, first?.first?.ifEmpty { null })
        }

        private fun JsonElement?.text(): String? = (this as? JsonPrimitive)?.contentOrNull?.ifBlank { null }
    }
}

/** An address with http:// outside the own network. */
class PlainHttpRefused : IOException("http is allowed in the own network only")

/** Lenient on purpose: ids come as numbers or strings, newer servers send fields this app does not know. */
val matJson = Json {
    ignoreUnknownKeys = true
    isLenient = true
    coerceInputValues = true
    explicitNulls = false
}

object MatHttp {
    fun client(userAgent: String): OkHttpClient = OkHttpClient.Builder()
        .connectTimeout(15, TimeUnit.SECONDS)
        .readTimeout(30, TimeUnit.SECONDS)
        .writeTimeout(60, TimeUnit.SECONDS)
        .addInterceptor(Interceptor { chain ->
            chain.proceed(chain.request().newBuilder().header("User-Agent", userAgent).header("Accept-Language", Locale.getDefault().toLanguageTag()).build())
        })
        // every hop, redirects too: nothing goes out unencrypted beyond the own network
        .addNetworkInterceptor(Interceptor { chain ->
            if (!MatServer.mayConnect(chain.request().url)) throw PlainHttpRefused()
            chain.proceed(chain.request())
        })
        .build()
}

/** The HTTP client of a Mat API: the base address (`https://paper.example.com/api/v1`) and the key of the device. */
class MatClient(val base: HttpUrl, val token: String?, val http: OkHttpClient) {
    /** For what the server works on while the app waits: moving files, reading a document anew. */
    val patient: MatClient by lazy { MatClient(base, token, http.newBuilder().readTimeout(10, TimeUnit.MINUTES).build()) }

    fun url(path: String, query: List<Pair<String, String?>> = emptyList()): HttpUrl = base.newBuilder().apply {
        path.split('/').filter(String::isNotEmpty).forEach(::addPathSegment)
        query.forEach { (key, value) -> if (value != null) addQueryParameter(key, value) }
    }.build()

    fun request(path: String, method: String = "GET", query: List<Pair<String, String?>> = emptyList(), body: RequestBody? = null): Request =
        Request.Builder().url(url(path, query)).apply {
            token?.let { header("Authorization", "Bearer $it") }
            header("Accept", "application/json")
            method(method, body ?: if (method == "GET" || method == "DELETE") null else ByteArray(0).toRequestBody())
        }.build()

    /** The raw answer; the caller closes it. */
    suspend fun open(request: Request): Response = http.newCall(request).await()

    suspend fun text(request: Request): String = withContext(Dispatchers.IO) {
        open(request).use { response ->
            val body = response.body.string()
            if (!response.isSuccessful) throw MatApiError.from(response.code, body)
            body
        }
    }

    suspend inline fun <reified T> get(path: String, query: List<Pair<String, String?>> = emptyList()): T = matJson.decodeFromString(text(request(path, "GET", query)))

    suspend inline fun <reified T> send(method: String, path: String, body: JsonElement? = null): T =
        matJson.decodeFromString(text(request(path, method, body = body?.toBody())))

    suspend fun call(method: String, path: String, body: JsonElement? = null, query: List<Pair<String, String?>> = emptyList()) {
        text(request(path, method, query, body?.toBody()))
    }

    companion object {
        private val JSON = "application/json; charset=utf-8".toMediaType()
        fun JsonElement.toBody(): RequestBody = toString().toRequestBody(JSON)
    }
}

suspend fun Call.await(): Response = suspendCancellableCoroutine { continuation ->
    continuation.invokeOnCancellation { cancel() }
    enqueue(object : Callback {
        override fun onFailure(call: Call, e: IOException) {
            if (continuation.isActive) continuation.resumeWithException(e)
        }

        override fun onResponse(call: Call, response: Response) {
            if (continuation.isActive) continuation.resume(response) else response.close()
        }
    })
}
