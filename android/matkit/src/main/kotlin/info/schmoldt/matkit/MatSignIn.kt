package info.schmoldt.matkit

import android.content.ActivityNotFoundException
import android.content.Context
import android.content.Intent
import android.net.Uri
import android.os.Build
import android.provider.Settings
import androidx.annotation.DrawableRes
import androidx.browser.customtabs.CustomTabsIntent
import androidx.compose.foundation.Image
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.heightIn
import androidx.compose.foundation.layout.imePadding
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.safeDrawingPadding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.widthIn
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.foundation.text.KeyboardActions
import androidx.compose.foundation.text.KeyboardOptions
import androidx.compose.foundation.verticalScroll
import androidx.compose.material3.Button
import androidx.compose.material3.CircularProgressIndicator
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.OutlinedTextField
import androidx.compose.material3.Surface
import androidx.compose.material3.Text
import androidx.compose.material3.TextButton
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.platform.testTag
import androidx.compose.ui.res.painterResource
import androidx.compose.ui.res.stringResource
import androidx.compose.ui.text.font.FontFamily
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.input.ImeAction
import androidx.compose.ui.text.input.KeyboardCapitalization
import androidx.compose.ui.text.input.KeyboardType
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.unit.dp
import androidx.lifecycle.ViewModel
import androidx.lifecycle.viewModelScope
import kotlinx.coroutines.CancellationException
import kotlinx.coroutines.Job
import kotlinx.coroutines.launch
import okhttp3.HttpUrl
import okhttp3.OkHttpClient

/** What the sign-in needs to know of the app: its API below the server (`api/v1`) and its client id (`matpaper-android`). */
data class SignInApp(val name: String, @param:DrawableRes val logo: Int, val claim: String, val example: String, val apiPath: String, val client: String)

/** The sign-in as it goes on; a view model, so turning the device does not end it. */
class SignInModel : ViewModel() {
    var address by mutableStateOf("")
    var start by mutableStateOf<DeviceStart?>(null)
        private set
    var working by mutableStateOf(false)
        private set
    var problem by mutableStateOf<Throwable?>(null)
        private set
    private var job: Job? = null

    fun connect(context: Context, app: SignInApp, http: OkHttpClient, store: ConnectionStore, done: (MatConnection) -> Unit) {
        val server = MatServer.normalize(address)
        problem = when {
            server == null -> OtherService()
            !MatServer.mayConnect(server) -> PlainHttpRefused()
            else -> null
        }
        if (server == null || problem != null || working) return
        working = true
        val deviceName = deviceName(context)
        job = viewModelScope.launch {
            try {
                val client = { url: HttpUrl -> MatClient(url.newBuilder().addPathSegments(app.apiPath).build(), null, http) }
                val (reached, started) = DeviceSignIn.start(server, client, app.client, deviceName)
                start = started
                openPage(context, started.verificationUrl)
                val token = DeviceSignIn.waitForToken(client(reached), started)
                val connection = store.add(reached.toString().trimEnd('/'), reached.host, token)
                start = null
                address = ""
                done(connection)
            } catch (error: CancellationException) {
                throw error
            } catch (error: Exception) {
                start = null
                problem = error
            } finally {
                working = false
            }
        }
    }

    fun cancel() {
        job?.cancel()
        start = null
        working = false
    }

    companion object {
        /** How the server lists the device: the name the person gave it, else the model. */
        fun deviceName(context: Context): String =
            Settings.Global.getString(context.contentResolver, Settings.Global.DEVICE_NAME)?.ifBlank { null } ?: "${Build.MANUFACTURER} ${Build.MODEL}".trim()
    }
}

/** Opens a page of the web in a tab over the app; only http and https. */
fun openPage(context: Context, address: String) {
    val uri = Uri.parse(address)
    if (uri.scheme != "https" && uri.scheme != "http") return
    try {
        CustomTabsIntent.Builder().setShowTitle(true).build().launchUrl(context, uri)
    } catch (_: ActivityNotFoundException) {
        runCatching { context.startActivity(Intent(Intent.ACTION_VIEW, uri)) }
    }
}

/** Address, then the code to allow in the browser. The app never sees a password. */
@Composable
fun MatSignInScreen(app: SignInApp, model: SignInModel, http: OkHttpClient, store: ConnectionStore, address: String = "", onCancel: (() -> Unit)? = null, onDone: (MatConnection) -> Unit) {
    val context = LocalContext.current
    LaunchedEffect(address) { if (model.address.isEmpty()) model.address = address }
    Surface(Modifier.fillMaxSize(), color = MaterialTheme.colorScheme.background) {
        Box(Modifier.safeDrawingPadding().imePadding().verticalScroll(rememberScrollState()), contentAlignment = Alignment.TopCenter) {
            Column(Modifier.widthIn(max = 440.dp).fillMaxWidth().padding(horizontal = 24.dp, vertical = 48.dp), horizontalAlignment = Alignment.CenterHorizontally, verticalArrangement = Arrangement.spacedBy(18.dp)) {
                Image(painterResource(app.logo), null, Modifier.size(88.dp).clip(RoundedCornerShape(20.dp)))
                Text(app.name, style = MaterialTheme.typography.headlineMedium, fontWeight = FontWeight.Bold)
                val started = model.start
                if (started == null) {
                    Text(app.claim, textAlign = TextAlign.Center, color = MaterialTheme.colorScheme.onSurfaceVariant)
                    val connect = { model.connect(context, app, http, store, onDone) }
                    OutlinedTextField(
                        model.address, { model.address = it }, Modifier.fillMaxWidth().testTag("address"), singleLine = true, enabled = !model.working,
                        label = { Text(stringResource(R.string.matkit_address)) }, placeholder = { Text(app.example) }, isError = model.problem != null,
                        supportingText = { Text(model.problem?.problemText(context) ?: stringResource(R.string.matkit_no_password)) },
                        keyboardOptions = KeyboardOptions(KeyboardCapitalization.None, autoCorrectEnabled = false, KeyboardType.Uri, ImeAction.Go),
                        keyboardActions = KeyboardActions(onGo = { connect() }),
                    )
                    Button(connect, Modifier.fillMaxWidth().heightIn(min = 52.dp).testTag("connect"), enabled = !model.working && model.address.isNotBlank()) {
                        if (model.working) CircularProgressIndicator(Modifier.size(22.dp), strokeWidth = 2.dp) else Text(stringResource(R.string.matkit_connect))
                    }
                    if (onCancel != null) TextButton(onCancel) { Text(stringResource(R.string.matkit_cancel)) }
                } else {
                    Text(stringResource(R.string.matkit_your_code), color = MaterialTheme.colorScheme.onSurfaceVariant)
                    Text(started.userCode, Modifier.testTag("code"), style = MaterialTheme.typography.displaySmall, fontFamily = FontFamily.Monospace, fontWeight = FontWeight.Bold)
                    Text(stringResource(R.string.matkit_code_hint), textAlign = TextAlign.Center, color = MaterialTheme.colorScheme.onSurfaceVariant)
                    Button({ openPage(context, started.verificationUrl) }, Modifier.fillMaxWidth().heightIn(min = 52.dp)) { Text(stringResource(R.string.matkit_open_browser)) }
                    Row(horizontalArrangement = Arrangement.spacedBy(12.dp), verticalAlignment = Alignment.CenterVertically) {
                        CircularProgressIndicator(Modifier.size(18.dp), strokeWidth = 2.dp)
                        Text(stringResource(R.string.matkit_waiting), color = MaterialTheme.colorScheme.onSurfaceVariant)
                    }
                    TextButton(model::cancel) { Text(stringResource(R.string.matkit_cancel)) }
                }
            }
        }
    }
}
