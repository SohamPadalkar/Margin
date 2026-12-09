package com.sohampadalkar.margin

import android.graphics.Bitmap
import android.graphics.Color
import android.graphics.RectF
import android.graphics.pdf.PdfRenderer
import android.os.Build
import android.os.ParcelFileDescriptor
import androidx.core.view.WindowCompat
import androidx.core.view.WindowInsetsCompat
import androidx.core.view.WindowInsetsControllerCompat
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.io.ByteArrayOutputStream
import java.io.File
import java.util.concurrent.Executors
import kotlin.math.roundToInt

class MainActivity : FlutterActivity() {
    private val pdfWorker = Executors.newSingleThreadExecutor()
    private val pdfAnalysisWorker = Executors.newSingleThreadExecutor()
    private var pdfChannel: MethodChannel? = null
    private var readerUiChannel: MethodChannel? = null

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        readerUiChannel = MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "margin/reader_ui")
        readerUiChannel?.setMethodCallHandler { call, result ->
            if (call.method != "setStatusBarHidden") {
                result.notImplemented()
                return@setMethodCallHandler
            }
            val controller = WindowCompat.getInsetsController(window, window.decorView)
            val statusBars = WindowInsetsCompat.Type.statusBars()
            if (call.arguments == true) {
                controller.systemBarsBehavior = WindowInsetsControllerCompat.BEHAVIOR_SHOW_TRANSIENT_BARS_BY_SWIPE
                controller.hide(statusBars)
            } else {
                controller.show(statusBars)
                controller.systemBarsBehavior = WindowInsetsControllerCompat.BEHAVIOR_DEFAULT
            }
            result.success(null)
        }
        pdfChannel = MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "margin/pdf")
        pdfChannel?.setMethodCallHandler { call, result ->
            val path = call.argument<String>("path")
            val page = call.argument<Int>("page")
            val pageRequired = call.method in setOf("render", "text", "chapterLines")
            val samplesRequired = call.method == "typographySamples" &&
                call.argument<List<Int>>("pages") == null
            if (path == null || (pageRequired && page == null) || samplesRequired) {
                result.error("arguments", "The PDF path or page is missing.", null)
                return@setMethodCallHandler
            }
            if (call.method !in setOf("count", "render", "text", "chapterLines", "typographySamples")) {
                result.notImplemented()
                return@setMethodCallHandler
            }
            val worker = if (call.method == "typographySamples") pdfAnalysisWorker else pdfWorker
            worker.execute {
                try {
                    val output = ParcelFileDescriptor.open(File(path), ParcelFileDescriptor.MODE_READ_ONLY).use { file ->
                        PdfRenderer(file).use { renderer ->
                            when (call.method) {
                                "count" -> renderer.pageCount
                                "text" -> readText(renderer, requireNotNull(page))
                                "chapterLines" -> readChapterLines(renderer, requireNotNull(page))
                                "typographySamples" -> readTypographySamples(
                                    renderer,
                                    call.argument<List<Int>>("pages").orEmpty(),
                                )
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

    private fun readText(renderer: PdfRenderer, index: Int): Map<String, Any> {
        if (Build.VERSION.SDK_INT < 35) {
            return mapOf(
                "page" to index,
                "lines" to emptyList<Map<String, Any>>(),
                "hasGraphics" to false,
                "fallbackReason" to "android-api-below-35",
            )
        }
        return renderer.openPage(index).use { page ->
            mapOf(
                "page" to index,
                "lines" to extractPageLines(page, index),
                "hasGraphics" to page.imageContents.isNotEmpty(),
            )
        }
    }

    private fun extractPageLines(page: PdfRenderer.Page, index: Int): List<Map<String, Any>> {
        if (Build.VERSION.SDK_INT < 35) return emptyList()
        return page.textContents.flatMap { content ->
            val lines = content.text.lines()
            val bounds = content.bounds
            if (lines.size == bounds.size) {
                lines.zip(bounds).map { (line, rect) ->
                    mapOf(
                        "text" to line,
                        "x" to rect.left,
                        "y" to rect.top,
                        "right" to rect.right,
                        "height" to rect.height(),
                        "pageWidth" to page.width,
                        "pageHeight" to page.height,
                        "page" to index,
                    )
                }
            } else {
                val rect = bounds.firstOrNull()
                listOf(
                    if (rect == null) {
                        mapOf("text" to content.text, "page" to index)
                    } else {
                        mapOf(
                            "text" to content.text,
                            "x" to rect.left,
                            "y" to rect.top,
                            "right" to rect.right,
                            "height" to rect.height(),
                            "pageWidth" to page.width,
                            "pageHeight" to page.height,
                            "page" to index,
                        )
                    },
                )
            }
        }
    }

    private fun readChapterLines(renderer: PdfRenderer, start: Int): List<List<Map<String, Any>>>? {
        if (Build.VERSION.SDK_INT < 35) return null
        return (start until minOf(start + 16, renderer.pageCount)).map { index ->
            renderer.openPage(index).use { page ->
                val lines = extractPageLines(page, index)
                val links = readPageGotoLinks(page, index, renderer.pageCount)
                val graphicsHint =
                    if (page.imageContents.isNotEmpty()) listOf(mapOf("hasGraphics" to true))
                    else emptyList()
                lines + links + graphicsHint
            }
        }
    }

    private fun readTypographySamples(
        renderer: PdfRenderer,
        pages: List<Int>,
    ): List<Map<String, Any>> {
        if (Build.VERSION.SDK_INT < 35) return emptyList()
        val samples = mutableListOf<Map<String, Any>>()
        for (index in pages.distinct().filter { it in 0 until renderer.pageCount }) {
            @Suppress("UNCHECKED_CAST")
            val lines = readText(renderer, index)["lines"] as List<Map<String, Any>>
            val candidates = lines.filter { (it["text"] as? String).orEmpty().isNotBlank() }
            val selected = if (candidates.size <= 96) {
                candidates
            } else {
                (0 until 96).map { position ->
                    candidates[position * (candidates.size - 1) / 95]
                }
            }
            samples += selected
        }
        return samples
    }

    private fun readPageGotoLinks(
        page: PdfRenderer.Page,
        index: Int,
        pageCount: Int,
    ): List<Map<String, Any>> {
        if (Build.VERSION.SDK_INT < 35) return emptyList()
        val lineEntries = page.textContents.flatMap { content ->
            val lines = content.text.lines()
            val bounds = content.bounds
            if (lines.size == bounds.size) {
                lines.zip(bounds)
            } else {
                bounds.map { rect -> content.text to rect }
            }
        }
        return page.gotoLinks.mapNotNull { link ->
            val target = link.destination.pageNumber
            if (target == index || target < 0 || target >= pageCount) return@mapNotNull null
            val matchedLines = lineEntries.filter { (text, textBounds) ->
                if (text.isBlank()) return@filter false
                val centerY = textBounds.centerY()
                link.bounds.any { bounds ->
                    centerY >= bounds.top - 2f &&
                        centerY <= bounds.bottom + 2f &&
                        RectF.intersects(textBounds, bounds)
                }
            }
            val label = matchedLines
                .map { it.first.trim() }
                .distinct()
                .joinToString(" ")
                .replace(Regex("\\s+"), " ")
                .trim()
            if (label.isEmpty() || label.length > 140) {
                null
            } else {
                val topY = link.bounds.minOfOrNull { it.top }
                buildMap {
                    put("text", label)
                    put("destination", target)
                    put("sourcePage", index)
                    if (topY != null) put("y", topY)
                }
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
        readerUiChannel?.setMethodCallHandler(null)
        readerUiChannel = null
        pdfChannel?.setMethodCallHandler(null)
        pdfChannel = null
        super.cleanUpFlutterEngine(flutterEngine)
    }

    override fun onDestroy() {
        pdfWorker.shutdown()
        pdfAnalysisWorker.shutdown()
        super.onDestroy()
    }
}
