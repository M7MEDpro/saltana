package dev.m7medpro.saltana

import android.Manifest
import android.content.ContentUris
import android.content.Intent
import android.content.pm.PackageManager
import android.media.MediaMetadataRetriever
import android.net.ConnectivityManager
import android.net.Network
import android.net.Uri
import android.os.Build
import android.os.Bundle
import android.os.Handler
import android.os.Looper
import android.provider.MediaStore
import android.provider.Settings
import com.ryanheise.audioservice.AudioServiceActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.util.concurrent.Executors

/** The few things only the phone itself can tell or do. */
class MainActivity : AudioServiceActivity() {
    private val work = Executors.newFixedThreadPool(3)
    private val main = Handler(Looper.getMainLooper())
    private var asking: MethodChannel.Result? = null
    private var sent: String? = null
    private var watch: ConnectivityManager.NetworkCallback? = null

    private val listen: String
        get() = if (Build.VERSION.SDK_INT >= 33) Manifest.permission.READ_MEDIA_AUDIO else Manifest.permission.READ_EXTERNAL_STORAGE

    override fun onCreate(state: Bundle?) {
        super.onCreate(state)
        // Turning the phone, or coming back to life, isn't sharing it again.
        if (state == null) take(intent)
    }

    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        take(intent)
    }

    private fun take(i: Intent?) {
        val again = (i?.flags ?: 0) and Intent.FLAG_ACTIVITY_LAUNCHED_FROM_HISTORY != 0
        if (i?.action == Intent.ACTION_SEND && !again) sent = i.getStringExtra(Intent.EXTRA_TEXT)
    }

    override fun configureFlutterEngine(engine: FlutterEngine) {
        super.configureFlutterEngine(engine)
        val phone = MethodChannel(engine.dartExecutor.binaryMessenger, "saltana/phone")
        val net = getSystemService(ConnectivityManager::class.java)
        fun tell(on: Boolean) = main.post { phone.invokeMethod("net", on) }
        watch = object : ConnectivityManager.NetworkCallback() {
            override fun onAvailable(network: Network) { tell(true) }
            // Moving to another net says onAvailable, so this is none at all.
            // Asked at this moment, the phone still names the one just lost.
            override fun onLost(network: Network) { tell(false) }
        }.also(net::registerDefaultNetworkCallback)
        phone.setMethodCallHandler { call, result ->
            when (call.method) {
                "net" -> result.success(net.activeNetwork != null)
                "songs" -> songs(result)
                "art" -> off(result) { art(Uri.parse(call.arguments as String)) }
                "metered" -> result.success(net.isActiveNetworkMetered)
                "shared" -> {
                    result.success(sent)
                    sent = null
                }
                "open" -> go(result, Intent(Intent.ACTION_VIEW, Uri.parse(call.arguments as String)))
                "share" -> go(
                    result,
                    Intent.createChooser(Intent(Intent.ACTION_SEND).setType("text/plain").putExtra(Intent.EXTRA_TEXT, call.arguments as String), null),
                )
                "settings" -> go(result, Intent(Settings.ACTION_APPLICATION_DETAILS_SETTINGS, Uri.fromParts("package", packageName, null)))
                else -> result.notImplemented()
            }
        }
    }

    private fun go(result: MethodChannel.Result, intent: Intent) = try {
        startActivity(intent)
        result.success(null)
    } catch (e: Exception) {
        result.error("nobody", e.message, null)
    }

    private fun <T> off(result: MethodChannel.Result, job: () -> T) {
        work.execute {
            val done = runCatching(job)
            main.post { done.fold({ result.success(it) }, { result.error("failed", it.message, null) }) }
        }
    }

    private fun songs(result: MethodChannel.Result) {
        if (checkSelfPermission(listen) == PackageManager.PERMISSION_GRANTED) return off(result, ::look)
        if (asking != null) return result.error("busy", null, null)
        asking = result
        requestPermissions(arrayOf(listen), ASK)
    }

    override fun onRequestPermissionsResult(code: Int, names: Array<out String>, answers: IntArray) {
        super.onRequestPermissionsResult(code, names, answers)
        if (code != ASK) return
        val result = asking ?: return
        asking = null
        if (answers.firstOrNull() == PackageManager.PERMISSION_GRANTED) off(result, ::look) else result.error("denied", null, null)
    }

    private fun look(): List<Map<String, Any?>> {
        val at = MediaStore.Audio.Media.EXTERNAL_CONTENT_URI
        val what = arrayOf(
            MediaStore.Audio.Media._ID,
            MediaStore.Audio.Media.TITLE,
            MediaStore.Audio.Media.DISPLAY_NAME,
            MediaStore.Audio.Media.ARTIST,
            MediaStore.Audio.Media.ALBUM,
            MediaStore.Audio.Media.DURATION,
        )
        val out = ArrayList<Map<String, Any?>>()
        // Voice notes and ringtones are audio too, but nobody plays them.
        contentResolver.query(at, what, "${MediaStore.Audio.Media.IS_MUSIC} != 0 AND ${MediaStore.Audio.Media.DURATION} > 45000", null, "${MediaStore.Audio.Media.DATE_ADDED} DESC")?.use { c ->
            while (c.moveToNext()) {
                out += mapOf(
                    "uri" to ContentUris.withAppendedId(at, c.getLong(0)).toString(),
                    "title" to c.getString(1),
                    "name" to c.getString(2),
                    "artist" to c.getString(3),
                    "album" to c.getString(4),
                    "ms" to c.getInt(5),
                )
            }
        }
        return out
    }

    private fun art(uri: Uri): ByteArray? {
        val r = MediaMetadataRetriever()
        return try {
            r.setDataSource(this, uri)
            r.embeddedPicture
        } finally {
            r.release()
        }
    }

    override fun onDestroy() {
        watch?.let(getSystemService(ConnectivityManager::class.java)::unregisterNetworkCallback)
        watch = null
        work.shutdown()
        super.onDestroy()
    }

    private companion object {
        const val ASK = 41
    }
}
