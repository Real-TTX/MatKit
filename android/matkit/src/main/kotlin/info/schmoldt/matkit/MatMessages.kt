package info.schmoldt.matkit

import android.content.ActivityNotFoundException
import android.content.ClipData
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.net.Uri
import android.webkit.MimeTypeMap
import androidx.compose.material3.SnackbarDuration
import androidx.compose.material3.SnackbarHost
import androidx.compose.material3.SnackbarHostState
import androidx.compose.material3.SnackbarResult
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.remember
import androidx.compose.ui.Modifier
import androidx.core.content.FileProvider
import kotlinx.coroutines.channels.BufferOverflow
import kotlinx.coroutines.flow.MutableSharedFlow
import java.io.File

/** A line at the bottom of the app: what was done, perhaps with a way back. */
data class Message(val text: String, val action: String? = null, val onAction: () -> Unit = {})

val messages = MutableSharedFlow<Message>(extraBufferCapacity = 8, onBufferOverflow = BufferOverflow.DROP_OLDEST)

@Composable
fun MatMessageHost(modifier: Modifier = Modifier) {
    val host = remember { SnackbarHostState() }
    LaunchedEffect(Unit) {
        messages.collect { message ->
            host.currentSnackbarData?.dismiss()
            if (host.showSnackbar(message.text, message.action, duration = if (message.action != null) SnackbarDuration.Long else SnackbarDuration.Short) == SnackbarResult.ActionPerformed) message.onAction()
        }
    }
    SnackbarHost(host, modifier)
}

/** Gives files to another app, to show one or to share them. The app needs the FileProvider `<package>.files`. */
fun handOver(context: Context, files: List<File>, view: Boolean = false) {
    if (files.isEmpty()) return
    val uris = files.map { FileProvider.getUriForFile(context, "${context.packageName}.files", it) }
    val types = files.map { MimeTypeMap.getSingleton().getMimeTypeFromExtension(it.extension.lowercase()) ?: "application/octet-stream" }.distinct()
    val type = types.singleOrNull() ?: types.map { it.substringBefore('/') }.distinct().singleOrNull()?.let { "$it/*" } ?: "*/*"
    val intent = when {
        view -> Intent(Intent.ACTION_VIEW).setDataAndType(uris.first(), type)
        uris.size == 1 -> Intent(Intent.ACTION_SEND).setType(type).putExtra(Intent.EXTRA_STREAM, uris.first())
        else -> Intent(Intent.ACTION_SEND_MULTIPLE).setType(type).putParcelableArrayListExtra(Intent.EXTRA_STREAM, ArrayList<Uri>(uris))
    }
    intent.clipData = ClipData.newRawUri(null, uris.first()).apply { uris.drop(1).forEach { addItem(ClipData.Item(it)) } }
    intent.addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)
    try {
        // the app itself is no place to share to
        val own = context.packageManager.queryIntentActivities(intent, 0).filter { it.activityInfo.packageName == context.packageName }.map { ComponentName(it.activityInfo.packageName, it.activityInfo.name) }
        context.startActivity(if (view) intent else Intent.createChooser(intent, null).putExtra(Intent.EXTRA_EXCLUDE_COMPONENTS, own.toTypedArray()))
    } catch (_: ActivityNotFoundException) {
        messages.tryEmit(Message(context.getString(R.string.matkit_no_app)))
    }
}

fun shareText(context: Context, text: String) = context.startActivity(Intent.createChooser(Intent(Intent.ACTION_SEND).setType("text/plain").putExtra(Intent.EXTRA_TEXT, text), null))

/** A name of a file that no folder of a server or of this device misunderstands. */
fun safeFileName(name: String): String =
    name.substringAfterLast('/').replace(Regex("""[\\/:*?"<>|\u0000-\u001f]"""), "_").trimStart('.').takeLast(120).ifBlank { "file" }
