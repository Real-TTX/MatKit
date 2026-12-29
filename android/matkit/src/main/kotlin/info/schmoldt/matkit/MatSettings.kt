package info.schmoldt.matkit

import android.content.Context
import android.content.Intent
import android.net.Uri
import android.os.Build
import android.provider.Settings
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.verticalScroll
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.automirrored.rounded.ArrowBack
import androidx.compose.material.icons.rounded.Add
import androidx.compose.material.icons.rounded.Dns
import androidx.compose.material3.AlertDialog
import androidx.compose.material3.ExperimentalMaterial3Api
import androidx.compose.material3.Icon
import androidx.compose.material3.IconButton
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.OutlinedTextField
import androidx.compose.material3.Scaffold
import androidx.compose.material3.Text
import androidx.compose.material3.TextButton
import androidx.compose.material3.TopAppBar
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.focus.FocusRequester
import androidx.compose.ui.focus.focusRequester
import androidx.compose.ui.text.TextRange
import androidx.compose.ui.text.input.TextFieldValue
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.platform.testTag
import androidx.compose.ui.res.stringResource
import androidx.compose.ui.unit.dp
import androidx.lifecycle.compose.collectAsStateWithLifecycle

/** A page of settings or facts: a column of sections, never wider than a page. */
@OptIn(ExperimentalMaterial3Api::class)
@Composable
fun MatPage(title: String, onBack: (() -> Unit)? = null, actions: @Composable () -> Unit = {}, content: @Composable () -> Unit) {
    Scaffold(topBar = {
        TopAppBar({ Text(title, maxLines = 1) }, navigationIcon = { if (onBack != null) IconButton(onBack) { Icon(Icons.AutoMirrored.Rounded.ArrowBack, stringResource(R.string.matkit_back)) } }, actions = { actions() })
    }, containerColor = MaterialTheme.colorScheme.background) { padding ->
        Column(Modifier.padding(padding).verticalScroll(rememberScrollState()).fillMaxWidth().padding(16.dp), horizontalAlignment = Alignment.CenterHorizontally) {
            Column(Modifier.matReadableWidth(), verticalArrangement = Arrangement.spacedBy(20.dp)) { content() }
        }
    }
}

/** The connections of the app in its settings and the way to one more. */
@Composable
fun MatConnections(store: ConnectionStore, onOpen: (MatConnection) -> Unit, onConnect: () -> Unit) {
    val connections by store.connections.collectAsStateWithLifecycle()
    val signedOut by store.signedOut.collectAsStateWithLifecycle()
    MatSection(stringResource(R.string.matkit_connections)) {
        connections.forEach { connection ->
            val out = connection.id in signedOut
            MatRow(connection.name, Modifier.testTag("connection"), subtitle = MatServer.display(connection.server), value = if (out) stringResource(R.string.matkit_state_signed_out) else null, icon = Icons.Rounded.Dns, chevron = true) { onOpen(connection) }
        }
        MatRow(stringResource(R.string.matkit_connect_server), icon = Icons.Rounded.Add, onClick = onConnect)
    }
}

/** One connection: its name, who is signed in, connect again, disconnect. [warning] says what would be lost with it. */
@Composable
fun MatConnectionPage(id: String, store: ConnectionStore, onBack: () -> Unit, onConnect: (String) -> Unit, warning: String? = null, onDisconnect: () -> Unit) {
    val connections by store.connections.collectAsStateWithLifecycle()
    val signedOut by store.signedOut.collectAsStateWithLifecycle()
    val connection = connections.firstOrNull { it.id == id } ?: return
    val context = LocalContext.current
    var renaming by remember { mutableStateOf(false) }
    var asking by remember { mutableStateOf(false) }
    MatPage(connection.name, onBack) {
        MatSection {
            MatRow(stringResource(R.string.matkit_name), value = connection.name, chevron = true) { renaming = true }
            MatRow(stringResource(R.string.matkit_address_short), value = MatServer.display(connection.server)) { openPage(context, connection.server) }
            connection.accountName?.let { MatRow(stringResource(R.string.matkit_signed_in_as), value = it) }
            if (id in signedOut) MatRow(stringResource(R.string.matkit_status), value = stringResource(R.string.matkit_state_signed_out))
        }
        MatSection {
            if (connections.size > 1 && store.current()?.id != id) MatRow(stringResource(R.string.matkit_show_connection), color = MaterialTheme.colorScheme.primary) { store.show(id) }
            MatRow(stringResource(R.string.matkit_connect_again), color = MaterialTheme.colorScheme.primary) { onConnect(connection.server) }
            MatRow(stringResource(R.string.matkit_disconnect), Modifier.testTag("disconnect"), color = LocalMatColors.current.error) { asking = true }
        }
    }
    if (renaming) MatTextQuestion(stringResource(R.string.matkit_name), connection.name, { renaming = false }) { store.rename(id, it) }
    if (asking) MatConfirm(stringResource(R.string.matkit_disconnect_question, connection.name), listOfNotNull(warning, stringResource(R.string.matkit_disconnect_hint)).joinToString("\n\n"), stringResource(R.string.matkit_disconnect_do), { asking = false }, danger = true) { onDisconnect() }
}

/** Asks for one line of text: a name; [mayBeEmpty]: emptied is an answer, too. */
@Composable
fun MatTextQuestion(title: String, value: String, onDismiss: () -> Unit, mayBeEmpty: Boolean = false, onDone: (String) -> Unit) {
    // the cursor stands behind the name, the keyboard is there
    var field by remember { mutableStateOf(TextFieldValue(value, TextRange(value.length))) }
    val text = field.text
    val focus = remember { FocusRequester() }
    LaunchedEffect(Unit) { focus.requestFocus() }
    AlertDialog(
        onDismissRequest = onDismiss, title = { Text(title) },
        text = { OutlinedTextField(field, { field = it }, Modifier.fillMaxWidth().focusRequester(focus).testTag("question"), singleLine = true) },
        confirmButton = { TextButton({ onDismiss(); onDone(text.trim()) }, Modifier.testTag("ok"), enabled = mayBeEmpty || text.isNotBlank()) { Text(stringResource(R.string.matkit_ok)) } },
        dismissButton = { TextButton(onDismiss) { Text(stringResource(R.string.matkit_cancel)) } },
    )
}

/** The end of the settings of every app: language, its full name and version, the pages of the maker. */
@Composable
fun MatAbout(name: String, version: String) {
    val context = LocalContext.current
    MatSection(stringResource(R.string.matkit_about)) {
        if (Build.VERSION.SDK_INT >= 33) MatRow(stringResource(R.string.matkit_language), value = context.resources.configuration.locales[0].let { it.getDisplayLanguage(it) }, chevron = true) { openLanguage(context) }
        MatRow(name, value = version)
        MatRow(stringResource(R.string.matkit_privacy), chevron = true) { openPage(context, "https://matthix.de/datenschutz") }
        MatRow(stringResource(R.string.matkit_help), chevron = true) { openPage(context, "https://matthix.de/app-support") }
        MatRow(stringResource(R.string.matkit_imprint), chevron = true) { openPage(context, "https://matthix.de/impressum") }
    }
}

private fun openLanguage(context: Context) {
    if (Build.VERSION.SDK_INT >= 33) runCatching { context.startActivity(Intent(Settings.ACTION_APP_LOCALE_SETTINGS, Uri.fromParts("package", context.packageName, null))) }
}
