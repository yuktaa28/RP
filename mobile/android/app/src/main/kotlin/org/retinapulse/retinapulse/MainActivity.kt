package org.retinapulse.retinapulse

import android.Manifest
import android.app.Activity
import android.content.Intent
import android.content.pm.PackageManager
import android.graphics.BitmapFactory
import android.net.Uri
import android.os.Bundle
import android.view.WindowManager
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import java.io.ByteArrayOutputStream
import java.util.concurrent.Executors

internal const val MAX_IMAGE_BYTES = 8 * 1024 * 1024
private const val CAMERA_REQUEST = 501
private const val GALLERY_REQUEST = 502

class MainActivity : FlutterActivity() {
    private val worker = Executors.newSingleThreadExecutor()
    private var pending: MethodChannel.Result? = null
    private var camera: CameraDialog? = null

    override fun onCreate(savedInstanceState: Bundle?) {
        window.addFlags(WindowManager.LayoutParams.FLAG_SECURE)
        super.onCreate(savedInstanceState)
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "retinapulse/images")
            .setMethodCallHandler(::pickImage)
    }

    private fun pickImage(call: MethodCall, result: MethodChannel.Result) {
        if (pending != null) return result.error("unavailable", null, null)
        if (call.method != "camera" && call.method != "gallery") return result.notImplemented()
        pending = result
        try {
            if (call.method == "gallery") {
                val intent = Intent(Intent.ACTION_GET_CONTENT).apply {
                    type = "image/*"
                    addCategory(Intent.CATEGORY_OPENABLE)
                    putExtra(Intent.EXTRA_LOCAL_ONLY, true)
                    putExtra(Intent.EXTRA_MIME_TYPES, arrayOf("image/jpeg", "image/png", "image/webp"))
                }
                startActivityForResult(Intent.createChooser(intent, call.argument<String>("chooseImage")), GALLERY_REQUEST)
            } else {
                camera = CameraDialog(
                    this, worker, call.argument<String>("guide").orEmpty(),
                    call.argument<String>("takePhoto").orEmpty(),
                    call.argument<String>("cancel").orEmpty(), ::complete,
                )
                if (checkSelfPermission(Manifest.permission.CAMERA) == PackageManager.PERMISSION_GRANTED) {
                    camera?.show()
                } else {
                    requestPermissions(arrayOf(Manifest.permission.CAMERA), CAMERA_REQUEST)
                }
            }
        } catch (_: Exception) {
            complete(error = "unavailable")
        }
    }

    override fun onRequestPermissionsResult(
        requestCode: Int, permissions: Array<out String>, grantResults: IntArray,
    ) {
        super.onRequestPermissionsResult(requestCode, permissions, grantResults)
        if (requestCode != CAMERA_REQUEST || camera == null) return
        if (grantResults.firstOrNull() == PackageManager.PERMISSION_GRANTED) {
            camera?.show()
        } else {
            complete(error = "permission")
        }
    }

    override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {
        super.onActivityResult(requestCode, resultCode, data)
        if (requestCode != GALLERY_REQUEST || pending == null) return
        if (resultCode != Activity.RESULT_OK) return complete()
        val uri = data?.data
        if (uri == null || uri.scheme != "content") return complete(error = "invalid")
        worker.execute {
            val bytes = try { readImage(uri) } catch (_: Exception) { null }
            runOnUiThread { complete(bytes, if (bytes == null) "invalid" else null) }
        }
    }

    // Never resolve real paths or copy patient images into the plaintext cache.
    private fun readImage(uri: Uri): ByteArray {
        val output = ByteArrayOutputStream()
        requireNotNull(contentResolver.openInputStream(uri)).use { input ->
            val buffer = ByteArray(16384)
            while (true) {
                val count = input.read(buffer)
                if (count < 0) break
                require(output.size() + count <= MAX_IMAGE_BYTES)
                output.write(buffer, 0, count)
            }
        }
        val bytes = output.toByteArray()
        val bounds = BitmapFactory.Options().apply { inJustDecodeBounds = true }
        BitmapFactory.decodeByteArray(bytes, 0, bytes.size, bounds)
        require(bounds.outWidth > 0 && bounds.outHeight > 0)
        require(bounds.outMimeType in listOf("image/jpeg", "image/png", "image/webp"))
        return bytes
    }

    private fun complete(bytes: ByteArray? = null, error: String? = null) {
        camera?.dismiss()
        camera = null
        val result = pending ?: return
        pending = null
        if (error == null) result.success(bytes) else result.error(error, null, null)
    }

    override fun onDestroy() {
        complete()
        worker.shutdown()
        super.onDestroy()
    }
}
