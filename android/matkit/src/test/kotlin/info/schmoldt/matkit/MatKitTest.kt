package info.schmoldt.matkit

import kotlinx.coroutines.runBlocking
import kotlinx.coroutines.test.runTest
import mockwebserver3.MockResponse
import mockwebserver3.MockWebServer
import org.junit.After
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertNull
import org.junit.Assert.assertThrows
import org.junit.Assert.assertTrue
import org.junit.Before
import org.junit.Test

class MatKitTest {
    private val server = MockWebServer()
    private val http = MatHttp.client("test")

    @Before fun start() = server.start()

    @After fun stop() = server.close()

    private fun client(token: String? = null) = MatClient(server.url("/api/v1"), token, http)

    private fun answer(code: Int, body: String) = server.enqueue(MockResponse(code = code, body = body))

    @Test fun addresses() {
        assertEquals("https://paper.example.com/", MatServer.normalize(" Paper.example.com/ ").toString())
        assertEquals("http://10.0.0.5:4830/", MatServer.normalize("http://10.0.0.5:4830/").toString())
        assertEquals("https://do.example.com/Login", MatServer.normalize("do.example.com/Login?ReturnUrl=https://x").toString())
        listOf("", "two words", "ftp://x").forEach { assertNull(it, MatServer.normalize(it)) }
    }

    @Test fun plainHttpInTheOwnNetworkOnly() {
        listOf("10.1.2.3", "192.168.1.9", "172.16.0.1", "100.64.0.1", "nas", "nas.local", "::1").forEach { assertTrue(it, MatServer.allowsPlainHttp(it)) }
        listOf("172.32.0.1", "100.128.0.1", "8.8.8.8", "paper.example.com").forEach { assertFalse(it, MatServer.allowsPlainHttp(it)) }
    }

    @Test fun errorsOfBothForms() {
        MatApiError.from(409, """{"errors":{"archiveSerialNumber":"Taken"}}""").let { assertEquals("Taken" to "archiveSerialNumber", it.serverMessage to it.field) }
        MatApiError.from(400, """{"message":"Nein","field":"path"}""").let { assertEquals("Nein" to "path", it.serverMessage to it.field) }
        assertNull(MatApiError.from(502, "<html>").serverMessage)
    }

    @Test fun sendsTheKeyAndReadsLooseIds() = runBlocking {
        answer(200, """{"token":7,"extra":true}""")
        assertEquals("7", client("mp_x").get<DeviceToken>("me", listOf("q" to "a+b")).token)
        val request = server.takeRequest()
        assertEquals("Bearer mp_x", request.headers["Authorization"])
        assertEquals("a+b", request.url.queryParameter("q"))
    }

    @Test fun waitsUntilThePersonAllowsIt() = runTest {
        answer(428, "{}")
        answer(503, "")
        answer(200, """{"token":"mp_1","accountName":"Anna"}""")
        assertEquals("Anna", DeviceSignIn.waitForToken(client(), DeviceStart("d", "ABCD-1234", "https://x"), now = { 0 }).accountName)
    }

    @Test fun deniedEndsTheWait() {
        answer(400, """{"errors":{"":"Abgelehnt"}}""")
        assertThrows(MatApiError::class.java) { runTest { DeviceSignIn.waitForToken(client(), DeviceStart("d", "c", "u"), now = { 0 }) } }
    }

    @Test fun findsTheServerBelowAPageOfIt() = runBlocking {
        answer(404, "nothing")
        answer(200, """{"deviceCode":"d","userCode":"c","verificationUrl":"https://x","interval":5,"expiresIn":600}""")
        val (reached, _) = DeviceSignIn.start(server.url("/Login"), { MatClient(it, null, http) }, "test", "Pixel")
        assertEquals("/", reached.encodedPath)
    }
}
