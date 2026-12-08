package com.sohampadalkar.margin

import android.graphics.Bitmap
import android.graphics.Color
import android.graphics.RectF
import android.graphics.pdf.PdfRenderer
import android.os.Build
import android.os.ParcelFileDescriptor
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.io.ByteArrayOutputStream
import java.io.File
import java.util.concurrent.Executors
import kotlin.math.roundToInt

class MainActivity : FlutterActivity() {
    private val pdfWorker = Executors.newSingleThreadExecutor()
    private var pdfChannel: MethodChannel? = null

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        pdfChannel = MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "margin/pdf")
        pdfChannel?.setMethodCallHandler { call, result ->
            val path = call.argument<String>("path")
            val page = call.argument<Int>("page")
            if (path == null || (call.method != "count" && page == null)) {
                result.error("arguments", "The PDF path or page is missing.", null)
                return@setMethodCallHandler
            }
            if (call.method !in setOf("count", "render", "text", "chapterLines")) {
                result.notImplemented()
                return@setMethodCallHandler
            }
            pdfWorker.execute {
                try {
                    val output = ParcelFileDescriptor.open(File(path), ParcelFileDescriptor.MODE_READ_ONLY).use { file ->
                        PdfRenderer(file).use { renderer ->
                            when (call.method) {
                                "count" -> renderer.pageCount
                                "text" -> readText(renderer, requireNotNull(page), preserveGraphics = true)
                                "chapterLines" -> readChapterLines(renderer, requireNotNull(page))
                                else -> render(renderer, requireNotNull(page))
                            }
                        }
                    }
                    runOnUiThread { result.success(output) }
                } catch (_: Exception) {
                    runOnUiThread { result.error("pdf", "The PDF is damaged, encrypted, or unavailable.", null) }
                }
            }
        }
    }

    private fun readText(
        renderer: PdfRenderer,
        index: Int,
        preserveGraphics: Boolean = false,
    ): List<Map<String, Any>>? {
        if (Build.VERSION.SDK_INT < 35) return null
        return renderer.openPage(index).use { page ->
            if (preserveGraphics && (page.width > page.height * 1.15 ||
                    page.imageContents.isNotEmpty())) return@use null
            page.textContents.flatMap { content ->
                val lines = content.text.lines()
                val bounds = content.bounds
                if (lines.size == bounds.size) {
                    lines.zip(bounds).map { (line, rect) ->
                        mapOf("text" to line, "x" to rect.left, "y" to rect.top,
                            "right" to rect.right, "height" to rect.height(),
                            "pageWidth" to page.width, "pageHeight" to page.height)
                    }
                } else {
                    val rect = bounds.firstOrNull()
                    listOf(if (rect == null) mapOf("text" to content.text) else
                        mapOf("text" to content.text, "x" to rect.left, "y" to rect.top,
                            "right" to rect.right, "height" to rect.height(),
                            "pageWidth" to page.width, "pageHeight" to page.height))
                }
            }
        }
    }

    private fun readChapterLines(renderer: PdfRenderer, start: Int): List<List<Map<String, Any>>>? {
        if (Build.VERSION.SDK_INT < 35) return null
        return (start until minOf(start + 16, renderer.pageCount)).map { index ->
            val lines = readText(renderer, index).orEmpty().take(64)
            if (index >= 32) lines else lines + readContentsLinks(renderer, index)
        }
    }

    private fun readContentsLinks(renderer: PdfRenderer, index: Int): List<Map<String, Any>> {
        return renderer.openPage(index).use { page ->
            val contents = page.textContents
            page.gotoLinks.mapNotNull { link ->
                val target = link.destination.pageNumber
                if (target <= index || target >= renderer.pageCount) return@mapNotNull null
                val label = contents.filter { run ->
                    run.bounds.any { textBounds ->
                        val centerY = textBounds.centerY()
                        link.bounds.any { bounds ->
                            centerY >= bounds.top && centerY <= bounds.bottom &&
                                RectF.intersects(textBounds, bounds)
                        }
                    }
                }.joinToString(" ") { it.text.trim() }.replace(Regex("\\s+"), " ").trim()
                if (label.isEmpty() || label.length > 120) null
                else mapOf("text" to label, "destination" to target)
            }
        }
    }

    private fun render(renderer: PdfRenderer, index: Int): ByteArray {
        return renderer.openPage(index).use { page ->
            val scale = 1800.0 / maxOf(page.width, page.height)
            val width = (page.width * scale).roundToInt().coerceAtLeast(1)
            val height = (page.height * scale).roundToInt().coerceAtLeast(1)
            val bitmap = Bitmap.createBitmap(width, height, Bitmap.Config.ARGB_8888)
            try {
                bitmap.eraseColor(Color.WHITE)
                page.render(bitmap, null, null, PdfRenderer.Page.RENDER_MODE_FOR_DISPLAY)
                ByteArrayOutputStream().use { bytes ->
                    bitmap.compress(Bitmap.CompressFormat.PNG, 100, bytes)
                    bytes.toByteArray()
                }
            } finally {
                bitmap.recycle()
            }
        }
    }

    override fun cleanUpFlutterEngine(flutterEngine: FlutterEngine) {
        pdfChannel?.setMethodCallHandler(null)
        pdfChannel = null
        super.cleanUpFlutterEngine(flutterEngine)
    }

    override fun onDestroy() {
        pdfWorker.shutdown()
        super.onDestroy()
    }
}
