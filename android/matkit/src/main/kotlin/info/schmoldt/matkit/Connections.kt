package info.schmoldt.matkit

import android.content.Context
import android.security.keystore.KeyGenParameterSpec
import android.security.keystore.KeyProperties
import android.util.Base64
import androidx.core.content.edit
import kotlinx.coroutines.flow.MutableStateFlow
import kotlinx.coroutines.flow.StateFlow
import kotlinx.serialization.Serializable
import java.security.KeyStore
import java.util.UUID
import javax.crypto.Cipher
import javax.crypto.KeyGenerator
import javax.crypto.SecretKey
import javax.crypto.spec.GCMParameterSpec

/** A server the app is connected to. Never a secret in this record: the key of the device is in the [SecretStore]. */
@Serializable
data class MatConnection(val id: String, val name: String, val server: String, val accountName: String? = null)

/** Small secrets, encrypted with a key of the Android Keystore that never leaves the device. */
class SecretStore(context: Context, name: String = "secrets") {
    private val values = context.getSharedPreferences(name, Context.MODE_PRIVATE)

    fun read(key: String): String? {
        val kept = values.getString(key, null) ?: return null
        return runCatching {
            val bytes = Base64.decode(kept, Base64.NO_WRAP)
            val cipher = Cipher.getInstance(TRANSFORMATION)
            cipher.init(Cipher.DECRYPT_MODE, secretKey(), GCMParameterSpec(128, bytes, 0, IV))
            String(cipher.doFinal(bytes, IV, bytes.size - IV))
        }.getOrNull()
    }

    fun write(key: String, value: String) {
        val cipher = Cipher.getInstance(TRANSFORMATION)
        cipher.init(Cipher.ENCRYPT_MODE, secretKey())
        val bytes = cipher.iv + cipher.doFinal(value.toByteArray())
        values.edit(commit = true) { putString(key, Base64.encodeToString(bytes, Base64.NO_WRAP)) }
    }

    fun remove(key: String) = values.edit(commit = true) { remove(key) }

    private fun secretKey(): SecretKey = synchronized(LOCK) {
        val store = KeyStore.getInstance(PROVIDER).apply { load(null) }
        (store.getKey(ALIAS, null) as? SecretKey)?.let { return it }
        val spec = KeyGenParameterSpec.Builder(ALIAS, KeyProperties.PURPOSE_ENCRYPT or KeyProperties.PURPOSE_DECRYPT)
            .setBlockModes(KeyProperties.BLOCK_MODE_GCM).setEncryptionPaddings(KeyProperties.ENCRYPTION_PADDING_NONE).setKeySize(256).build()
        KeyGenerator.getInstance(KeyProperties.KEY_ALGORITHM_AES, PROVIDER).apply { init(spec) }.generateKey()
    }

    private companion object {
        const val PROVIDER = "AndroidKeyStore"
        const val ALIAS = "matkit.secrets"
        const val TRANSFORMATION = "AES/GCM/NoPadding"
        const val IV = 12
        val LOCK = Any()
    }
}

/** The connections of the app and the one shown. */
class ConnectionStore(context: Context, private val secrets: SecretStore = SecretStore(context)) {
    private val values = context.getSharedPreferences("connections", Context.MODE_PRIVATE)
    private val all = MutableStateFlow(values.getString("all", null)?.let { runCatching { matJson.decodeFromString<List<MatConnection>>(it) }.getOrNull() } ?: emptyList())
    private val shown = MutableStateFlow(values.getString("shown", null))
    private val refused = MutableStateFlow(emptySet<String>())

    val connections: StateFlow<List<MatConnection>> = all
    val shownId: StateFlow<String?> = shown
    /** Connections whose server no longer accepts the device. */
    val signedOut: StateFlow<Set<String>> = refused

    fun current(): MatConnection? = all.value.firstOrNull { it.id == shown.value } ?: all.value.firstOrNull()

    fun find(id: String): MatConnection? = all.value.firstOrNull { it.id == id }

    fun token(id: String): String? = secrets.read("token.$id")

    /** A server connected again keeps its record (and what was kept for it). */
    @Synchronized
    fun add(server: String, name: String, token: DeviceToken): MatConnection {
        val old = all.value.firstOrNull { it.server == server }
        val connection = old?.copy(accountName = token.accountName) ?: MatConnection(UUID.randomUUID().toString(), name, server, token.accountName)
        secrets.write("token.${connection.id}", token.token)
        refused.value -= connection.id
        save(if (old == null) all.value + connection else all.value.map { if (it.id == old.id) connection else it })
        show(connection.id)
        return connection
    }

    @Synchronized
    fun rename(id: String, name: String) = save(all.value.map { if (it.id == id) it.copy(name = name) else it })

    @Synchronized
    fun remove(id: String) {
        secrets.remove("token.$id")
        refused.value -= id
        save(all.value.filter { it.id != id })
        if (shown.value == id) show(all.value.firstOrNull()?.id)
    }

    fun show(id: String?) {
        values.edit { putString("shown", id) }
        shown.value = id
    }

    fun markSignedOut(id: String) {
        refused.value += id
    }

    private fun save(list: List<MatConnection>) {
        values.edit(commit = true) { putString("all", matJson.encodeToString(list)) }
        all.value = list
    }
}
