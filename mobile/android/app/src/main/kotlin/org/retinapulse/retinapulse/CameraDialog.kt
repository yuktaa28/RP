package org.retinapulse.retinapulse

import android.app.Dialog
import android.graphics.Bitmap
import android.graphics.BitmapFactory
import android.graphics.Canvas
import android.graphics.Color
import android.graphics.Matrix
import android.graphics.Paint
import android.os.Bundle
import android.util.Size
import android.view.Gravity
import android.view.View
import android.view.ViewGroup.LayoutParams.MATCH_PARENT
import android.view.ViewGroup.LayoutParams.WRAP_CONTENT
import android.view.WindowManager
import android.widget.Button
import android.widget.FrameLayout
import android.widget.LinearLayout
import android.widget.TextView
import androidx.camera.core.CameraInfo
import androidx.camera.core.CameraSelector
import androidx.camera.core.ImageCapture
import androidx.camera.core.ImageCaptureException
import androidx.camera.core.ImageProxy
import androidx.camera.core.Preview
import androidx.camera.core.resolutionselector.ResolutionSelector
import androidx.camera.core.resolutionselector.ResolutionStrategy
import androidx.camera.lifecycle.ProcessCameraProvider
import androidx.camera.view.PreviewView
import androidx.core.content.ContextCompat
import java.io.ByteArrayOutputStream
import java.util.concurrent.Executor

/** Capture directly into memory. Camera intents and file outputs can leave plaintext behind. */
internal class CameraDialog(
    private val host: MainActivity,
    private val worker: Executor,
    private val guide: String,
    private val takePhoto: String,
    private val cancelLabel: String,
    private val complete: (ByteArray?, String?) -> Unit,
) : Dialog(host, android.R.style.Theme_Material_NoActionBar) {
    private val viewfinder = PreviewView(context)
    private val shutter = Button(context)
    private var capturing = false
    private var provider: ProcessCameraProvider? = null
    private var cameraInfo: CameraInfo? = null
    private val main = ContextCompat.getMainExecutor(host)
    private val density = context.resources.displayMetrics.density
    private fun dp(value: Int) = (value * density).toInt()

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        window?.addFlags(WindowManager.LayoutParams.FLAG_SECURE)
        setOnCancelListener { complete(null, null) }
        val layout = LinearLayout(context).apply {
            orientation = LinearLayout.VERTICAL
            fitsSystemWindows = true
            setBackgroundColor(Color.BLACK)
        }
        layout.addView(TextView(context).apply {
            text = guide
            textSize = 18f
            gravity = Gravity.CENTER
            setTextColor(Color.WHITE)
            setPadding(dp(12), dp(12), dp(12), dp(12))
        }, MATCH_PARENT, WRAP_CONTENT)
        viewfinder.scaleType = PreviewView.ScaleType.FIT_CENTER
        layout.addView(FrameLayout(context).apply {
            addView(viewfinder)
            addView(object : View(context) {
                private val ring = Paint(Paint.ANTI_ALIAS_FLAG).apply {
                    style = Paint.Style.STROKE
                    strokeWidth = 3 * density
                    color = Color.WHITE
                    setShadowLayer(3 * density, 0f, 0f, Color.BLACK)
                }

                override fun onDraw(canvas: Canvas) {
                    canvas.drawCircle(width / 2f, height / 2f, minOf(width, height) * .34f, ring)
                }
            })
        }, LinearLayout.LayoutParams(MATCH_PARENT, 0, 1f))
        val buttons = LinearLayout(context).apply {
            setPadding(dp(12), dp(8), dp(12), dp(8))
            gravity = Gravity.CENTER
        }
        buttons.addView(Button(context).apply {
            text = cancelLabel
            isAllCaps = false
            minHeight = dp(60)
            setOnClickListener { cancel() }
        }, LinearLayout.LayoutParams(0, WRAP_CONTENT, 1f))
        shutter.apply {
            text = takePhoto
            isAllCaps = false
            isEnabled = false
            minHeight = dp(60)
            setBackgroundColor(Color.rgb(0, 104, 100))
            setTextColor(Color.WHITE)
        }
        buttons.addView(shutter, LinearLayout.LayoutParams(0, WRAP_CONTENT, 1.4f))
        layout.addView(buttons, MATCH_PARENT, WRAP_CONTENT)
        setContentView(layout)
        viewfinder.post { if (isShowing) startCamera() }
    }

    private fun startCamera() {
        val future = ProcessCameraProvider.getInstance(host)
        future.addListener({
            if (!isShowing) return@addListener
            try {
                val cameras = future.get()
                provider = cameras
                val selector = if (cameras.hasCamera(CameraSelector.DEFAULT_BACK_CAMERA)) {
                    CameraSelector.DEFAULT_BACK_CAMERA
                } else {
                    CameraSelector.DEFAULT_FRONT_CAMERA
                }
                val preview = Preview.Builder().build()
                preview.setSurfaceProvider(viewfinder.surfaceProvider)
                val resolution = ResolutionSelector.Builder().setResolutionStrategy(
                    ResolutionStrategy(Size(1600, 1200), ResolutionStrategy.FALLBACK_RULE_CLOSEST_LOWER_THEN_HIGHER)
                ).build()
                val capture = ImageCapture.Builder()
                    .setCaptureMode(ImageCapture.CAPTURE_MODE_MINIMIZE_LATENCY)
                    .setResolutionSelector(resolution)
                    .build()
                val camera = cameras.bindToLifecycle(host, selector, preview, capture)
                cameraInfo = camera.cameraInfo
                viewfinder.previewStreamState.observe(host) {
                    shutter.isEnabled = !capturing && it == PreviewView.StreamState.STREAMING
                }
                camera.cameraInfo.cameraState.observe(host) {
                    if (isShowing && it.error != null) complete(null, "unavailable")
                }
                shutter.setOnClickListener {
                    capturing = true
                    shutter.isEnabled = false
                    capture.targetRotation = viewfinder.display.rotation
                    capture.takePicture(worker, callback)
                }
            } catch (_: Exception) {
                complete(null, "unavailable")
            }
        }, main)
    }

    private val callback = object : ImageCapture.OnImageCapturedCallback() {
        override fun onCaptureSuccess(image: ImageProxy) {
            val bytes = try {
                image.uprightJpeg()
            } catch (_: Exception) {
                null
            } finally {
                image.close()
            }
            main.execute {
                if (isShowing) complete(bytes, if (bytes == null) "invalid" else null)
            }
        }

        override fun onError(exception: ImageCaptureException) {
            main.execute { if (isShowing) complete(null, "unavailable") }
        }
    }

    override fun dismiss() {
        cameraInfo?.cameraState?.removeObservers(host)
        cameraInfo = null
        viewfinder.previewStreamState.removeObservers(host)
        provider?.unbindAll()
        provider = null
        super.dismiss()
    }
}

// CameraX's in-memory capture returns a sensor JPEG plus the display rotation.
private fun ImageProxy.uprightJpeg(): ByteArray {
    val buffer = planes[0].buffer
    require(buffer.remaining() in 1..MAX_IMAGE_BYTES)
    val jpeg = ByteArray(buffer.remaining())
    buffer.get(jpeg)
    val degrees = imageInfo.rotationDegrees
    if (degrees == 0) return jpeg
    val options = BitmapFactory.Options().apply {
        inSampleSize = 1
        while (maxOf(width, height) / inSampleSize > 2048) inSampleSize *= 2
    }
    val bitmap = requireNotNull(BitmapFactory.decodeByteArray(jpeg, 0, jpeg.size, options))
    val matrix = Matrix().apply { postRotate(degrees.toFloat()) }
    val rotated = Bitmap.createBitmap(bitmap, 0, 0, bitmap.width, bitmap.height, matrix, true)
    bitmap.recycle()
    val output = ByteArrayOutputStream()
    try {
        check(rotated.compress(Bitmap.CompressFormat.JPEG, 94, output))
        require(output.size() <= MAX_IMAGE_BYTES)
        return output.toByteArray()
    } finally {
        rotated.recycle()
    }
}
