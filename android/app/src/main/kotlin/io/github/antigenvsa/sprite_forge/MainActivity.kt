package io.github.antigenvsa.sprite_forge

import android.content.ContentValues
import android.os.Build
import android.os.Environment
import android.provider.MediaStore
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.io.IOException

class MainActivity : FlutterActivity() {
    private val channelName = "io.github.antigenvsa.sprite_forge/native"

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, channelName)
            .setMethodCallHandler { call, result ->
                if (call.method != "saveToGallery") {
                    result.notImplemented()
                    return@setMethodCallHandler
                }
                val bytes = call.argument<ByteArray>("bytes")
                val name = call.argument<String>("name") ?: "sprite.png"
                val mime = call.argument<String>("mimeType") ?: "image/png"
                if (bytes == null) {
                    result.error("INVALID_ARGS", "Missing image bytes.", null)
                    return@setMethodCallHandler
                }
                if (Build.VERSION.SDK_INT < Build.VERSION_CODES.Q) {
                    result.error(
                        "UNSUPPORTED",
                        "Saving to the gallery needs Android 10 or newer.",
                        null
                    )
                    return@setMethodCallHandler
                }
                try {
                    val resolver = applicationContext.contentResolver
                    val values = ContentValues().apply {
                        put(MediaStore.Images.Media.DISPLAY_NAME, name)
                        put(MediaStore.Images.Media.MIME_TYPE, mime)
                        put(
                            MediaStore.Images.Media.RELATIVE_PATH,
                            Environment.DIRECTORY_PICTURES + "/SpriteForge"
                        )
                        put(MediaStore.Images.Media.IS_PENDING, 1)
                    }
                    val collection = MediaStore.Images.Media.getContentUri(
                        MediaStore.VOLUME_EXTERNAL_PRIMARY
                    )
                    val uri = resolver.insert(collection, values)
                    if (uri == null) {
                        result.error("SAVE_FAILED", "Could not create a gallery entry.", null)
                        return@setMethodCallHandler
                    }
                    try {
                        val stream = resolver.openOutputStream(uri)
                            ?: throw IOException("Could not open the output stream.")
                        stream.use { out -> out.write(bytes) }
                        values.clear()
                        values.put(MediaStore.Images.Media.IS_PENDING, 0)
                        resolver.update(uri, values, null, null)
                        result.success(uri.toString())
                    } catch (e: Exception) {
                        try {
                            resolver.delete(uri, null, null)
                        } catch (_: Exception) {
                        }
                        result.error(
                            "SAVE_FAILED",
                            e.message ?: "Could not write the image.",
                            null
                        )
                    }
                } catch (e: Exception) {
                    result.error(
                        "SAVE_FAILED",
                        e.message ?: "Could not save to the gallery.",
                        null
                    )
                }
            }
    }
}
