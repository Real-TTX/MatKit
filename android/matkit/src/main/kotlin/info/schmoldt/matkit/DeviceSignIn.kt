package info.schmoldt.matkit

import kotlinx.coroutines.delay
import kotlinx.serialization.Serializable
import kotlinx.serialization.SerializationException
import kotlinx.serialization.json.buildJsonObject
import kotlinx.serialization.json.put
import okhttp3.HttpUrl
import java.io.IOException

@Serializable
data class DeviceStart(val deviceCode: String, val userCode: String, val verificationUrl: String, val interval: Int = 5, val expiresIn: Int = 600)

@Serializable
data class DeviceToken(val token: String, val accountName: String? = null)

class CodeExpired : IOException("expired")

/** The sign-in of a device (RFC 8628 in short): no password in the app – the person allows the device in the browser, the app polls until it gets its key. */
object DeviceSignIn {
    /** Starts it at the address as typed, else at the root of the server; answers the server that answered. */
    suspend fun start(server: HttpUrl, client: (HttpUrl) -> MatClient, app: String, deviceName: String): Pair<HttpUrl, DeviceStart> {
        var failure: Exception? = null
        for (candidate in MatServer.candidates(server)) {
            try {
                return candidate to client(candidate).send("POST", "device/start", buildJsonObject {
                    put("client", app)
                    put("deviceName", deviceName)
                })
            } catch (error: MatApiError) {
                // there is no key yet: a 401 or 404 means that something else answers there
                failure = failure ?: if (error.status == 401 || error.status == 404) OtherService() else error
            } catch (_: SerializationException) {
                failure = failure ?: OtherService()
            }
        }
        throw failure ?: OtherService()
    }

    /** The key once the person allowed it, null while they have not (428, 202). Denied: the error of the server. */
    suspend fun poll(client: MatClient, deviceCode: String): DeviceToken? = try {
        client.send<DeviceToken>("POST", "device/poll", buildJsonObject { put("deviceCode", deviceCode) })
    } catch (error: MatApiError) {
        if (error.status == 428 || error.status == 202) null else throw error
    }

    suspend fun waitForToken(client: MatClient, start: DeviceStart, now: () -> Long = System::currentTimeMillis): DeviceToken {
        val deadline = now() + maxOf(start.expiresIn, 30) * 1000L
        var interval = start.interval.coerceIn(1, 30) * 1000L
        while (now() < deadline) {
            delay(interval)
            try {
                poll(client, start.deviceCode)?.let { return it }
            } catch (error: MatApiError) {
                when (error.status) {
                    429 -> interval += 5000
                    408, 502, 503, 504 -> Unit
                    else -> throw error
                }
            } catch (_: IOException) {
                // a moment without a network: Android may take the connection while the person is in the browser
            }
        }
        throw CodeExpired()
    }
}

/** Something answers at the address, but not the app asked for. */
class OtherService : IOException("another service")
