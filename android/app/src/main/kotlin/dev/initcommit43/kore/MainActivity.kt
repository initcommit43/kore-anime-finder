package dev.initcommit43.kore

import android.content.ContentResolver
import android.content.Intent
import android.net.Uri
import android.os.Build
import android.os.Bundle
import android.os.Handler
import android.os.Looper
import android.webkit.MimeTypeMap
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.io.File
import java.util.UUID
import java.util.concurrent.Executors

/**
 * Receives images from the share sheet (ACTION_SEND, any image type) and hands them
 * to Flutter as a path in the app cache over the `kore/share` channel.
 *
 * Cold start: the share is kept until Dart asks for it (`getInitialShare`).
 * Warm start: once Dart has asked, later shares are pushed (`onShare`).
 * Either way each share is delivered exactly once.
 */
class MainActivity : FlutterActivity() {
    private val main = Handler(Looper.getMainLooper())

    /** One thread, so shares are copied and delivered in order. */
    private val copier = Executors.newSingleThreadExecutor()

    private var channel: MethodChannel? = null

    /** True once Dart has asked for the initial share. */
    private var dartReady = false

    /** A share Dart hasn't received yet. */
    private var pending: String? = null

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        // A recreated activity or one opened from Recents carries the old
        // share intent again; it was already handled.
        val relaunched = savedInstanceState != null ||
            intent.flags and Intent.FLAG_ACTIVITY_LAUNCHED_FROM_HISTORY != 0
        copier.execute { shareDir().listFiles()?.forEach { it.delete() } }
        if (!relaunched) receive(intent)
    }

    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        setIntent(intent)
        receive(intent)
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        channel = MethodChannel(flutterEngine.dartExecutor.binaryMessenger, CHANNEL).apply {
            setMethodCallHandler { call, result ->
                when (call.method) {
                    "getInitialShare" -> {
                        dartReady = true
                        result.success(pending)
                        pending = null
                    }
                    else -> result.notImplemented()
                }
            }
        }
    }

    override fun onDestroy() {
        channel?.setMethodCallHandler(null)
        channel = null
        copier.shutdown()
        super.onDestroy()
    }

    private fun receive(intent: Intent?) {
        if (intent?.action != Intent.ACTION_SEND) return
        val uri = streamUri(intent) ?: return
        copier.execute {
            val path = copyToCache(uri, intent.type) ?: return@execute
            main.post { deliver(path) }
        }
    }

    private fun deliver(path: String) {
        val channel = channel
        if (dartReady && channel != null) {
            channel.invokeMethod("onShare", path)
        } else {
            pending = path
        }
    }

    /**
     * Copies the shared image into the cache under a name the app makes up.
     * The sender's file name and path are never used. Returns null for
     * anything that isn't a readable image from another app.
     */
    private fun copyToCache(uri: Uri, intentType: String?): String? {
        if (uri.scheme != ContentResolver.SCHEME_CONTENT) return null
        // Don't let another app make us read our own private files.
        val authority = uri.authority ?: return null
        val provider = packageManager.resolveContentProvider(authority, 0)
        if (provider == null || provider.packageName == packageName) return null

        val mime = contentResolver.getType(uri) ?: intentType ?: return null
        if (!mime.startsWith("image/")) return null
        val extension = MimeTypeMap.getSingleton().getExtensionFromMimeType(mime) ?: "img"
        val target = File(shareDir(), "${UUID.randomUUID()}.$extension")
        return try {
            val input = contentResolver.openInputStream(uri) ?: return null
            input.use { source ->
                target.outputStream().use { sink ->
                    val buffer = ByteArray(64 * 1024)
                    var total = 0L
                    while (true) {
                        val read = source.read(buffer)
                        if (read < 0) break
                        total += read
                        if (total > MAX_BYTES) throw TooLarge()
                        sink.write(buffer, 0, read)
                    }
                }
            }
            target.absolutePath
        } catch (e: Exception) {
            target.delete()
            null
        }
    }

    private fun shareDir(): File = File(cacheDir, "shared").apply { mkdirs() }

    @Suppress("DEPRECATION")
    private fun streamUri(intent: Intent): Uri? =
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
            intent.getParcelableExtra(Intent.EXTRA_STREAM, Uri::class.java)
        } else {
            intent.getParcelableExtra(Intent.EXTRA_STREAM)
        }

    private class TooLarge : Exception()

    companion object {
        private const val CHANNEL = "kore/share"

        /** Far above any screenshot; keeps a hostile stream from filling the disk. */
        private const val MAX_BYTES = 50L * 1024 * 1024
    }
}
