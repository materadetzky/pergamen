package app.pergamen.students.widget

import android.app.PendingIntent
import android.appwidget.AppWidgetManager
import android.appwidget.AppWidgetProvider
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.graphics.Bitmap
import android.graphics.Canvas
import android.graphics.Color
import android.graphics.LinearGradient
import android.graphics.Paint
import android.graphics.Path
import android.graphics.RectF
import android.graphics.Shader
import android.graphics.Typeface
import android.os.Bundle
import android.util.Log
import android.widget.RemoteViews
import app.pergamen.students.MainActivity
import app.pergamen.students.R
import org.json.JSONArray
import org.json.JSONObject
import kotlin.math.max
import kotlin.math.min
import kotlin.math.sqrt

enum class WidgetSize {
    SMALL,
    MEDIUM,
    LARGE
}

class PergamenWidgetSmallProvider : BasePergamenWidgetProvider(156f, 156f, WidgetSize.SMALL)
class PergamenWidgetMediumProvider : BasePergamenWidgetProvider(328f, 156f, WidgetSize.MEDIUM)
class PergamenWidgetLargeProvider : BasePergamenWidgetProvider(328f, 328f, WidgetSize.LARGE)

abstract class BasePergamenWidgetProvider(
    private val defaultWidthDp: Float,
    private val defaultHeightDp: Float,
    private val defaultSize: WidgetSize
) : AppWidgetProvider() {

    override fun onUpdate(
        context: Context,
        appWidgetManager: AppWidgetManager,
        appWidgetIds: IntArray
    ) {
        for (appWidgetId in appWidgetIds) {
            PergamenWidgetUpdater.updateSingleWidget(
                context = context,
                appWidgetManager = appWidgetManager,
                appWidgetId = appWidgetId,
                defaultWidthDp = defaultWidthDp,
                defaultHeightDp = defaultHeightDp,
                fallbackSize = defaultSize
            )
        }
    }

    override fun onAppWidgetOptionsChanged(
        context: Context,
        appWidgetManager: AppWidgetManager,
        appWidgetId: Int,
        newOptions: Bundle
    ) {
        super.onAppWidgetOptionsChanged(context, appWidgetManager, appWidgetId, newOptions)
        PergamenWidgetUpdater.updateSingleWidget(
            context = context,
            appWidgetManager = appWidgetManager,
            appWidgetId = appWidgetId,
            defaultWidthDp = defaultWidthDp,
            defaultHeightDp = defaultHeightDp,
            fallbackSize = defaultSize
        )
    }
}

object PergamenWidgetUpdater {
    private const val TAG = "PergamenHomeWidget"
    private const val PREFS_NAME = "pergamen_home_widget"
    private const val KEY_PAYLOAD = "payload_json"

    fun saveAndRefreshAll(context: Context, json: String) {
        try {
            context.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
                .edit()
                .putString(KEY_PAYLOAD, json)
                .apply()
            refreshAll(context)
        } catch (e: Exception) {
            Log.e(TAG, "Failed saving widget payload", e)
        }
    }

    fun refreshAll(context: Context) {
        try {
            val mgr = AppWidgetManager.getInstance(context)
            val providers = listOf(
                Triple(PergamenWidgetSmallProvider::class.java, Pair(156f, 156f), WidgetSize.SMALL),
                Triple(PergamenWidgetMediumProvider::class.java, Pair(328f, 156f), WidgetSize.MEDIUM),
                Triple(PergamenWidgetLargeProvider::class.java, Pair(328f, 328f), WidgetSize.LARGE)
            )
            for ((cls, dims, size) in providers) {
                val ids = mgr.getAppWidgetIds(ComponentName(context, cls))
                for (id in ids) {
                    updateSingleWidget(context, mgr, id, dims.first, dims.second, size)
                }
            }
        } catch (e: Exception) {
            Log.e(TAG, "Failed refreshing widgets", e)
        }
    }

    fun updateSingleWidget(
        context: Context,
        appWidgetManager: AppWidgetManager,
        appWidgetId: Int,
        defaultWidthDp: Float,
        defaultHeightDp: Float,
        fallbackSize: WidgetSize
    ) {
        try {
            val opts = appWidgetManager.getAppWidgetOptions(appWidgetId)
            val minW = opts.getInt(AppWidgetManager.OPTION_APPWIDGET_MIN_WIDTH, 0)
            val minH = opts.getInt(AppWidgetManager.OPTION_APPWIDGET_MIN_HEIGHT, 0)

            val wDp = if (minW > 40) minW.toFloat() else defaultWidthDp
            val hDp = if (minH > 40) minH.toFloat() else defaultHeightDp

            val effectiveSize = when {
                minW <= 40 && minH <= 40 -> fallbackSize
                hDp >= 225f -> WidgetSize.LARGE
                wDp >= 215f -> WidgetSize.MEDIUM
                else -> WidgetSize.SMALL
            }

            val rawJson = context.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
                .getString(KEY_PAYLOAD, null)
            val root = if (!rawJson.isNullOrBlank()) {
                try {
                    JSONObject(rawJson)
                } catch (_: Exception) {
                    JSONObject()
                }
            } else {
                JSONObject()
            }

            val bmp = PergamenWidgetRenderer.render(context, root, wDp, hDp, effectiveSize)

            val views = RemoteViews(context.packageName, R.layout.pergamen_home_widget)
            views.setImageViewBitmap(R.id.pergamen_widget_image, bmp)

            val launchIntent = Intent(context, MainActivity::class.java).apply {
                flags = Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_CLEAR_TOP
            }
            val pendingIntent = PendingIntent.getActivity(
                context,
                appWidgetId,
                launchIntent,
                PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
            )
            views.setOnClickPendingIntent(R.id.pergamen_widget_root, pendingIntent)

            appWidgetManager.updateAppWidget(appWidgetId, views)
        } catch (e: Exception) {
            Log.e(TAG, "Error updating widget $appWidgetId", e)
        }
    }
}

private object PergamenWidgetRenderer {

    private fun parseColorSafe(hex: String?, fallback: Int): Int {
        if (hex.isNullOrBlank()) return fallback
        return try {
            Color.parseColor(hex.trim())
        } catch (_: Exception) {
            fallback
        }
    }

    private fun withAlpha(color: Int, alpha: Int): Int {
        return Color.argb(
            alpha.coerceIn(0, 255),
            Color.red(color),
            Color.green(color),
            Color.blue(color)
        )
    }

    private fun ellipsize(text: String, paint: Paint, maxWidth: Float): String {
        if (text.isEmpty() || maxWidth <= 0f) return ""
        if (paint.measureText(text) <= maxWidth) return text
        val ellipsis = "…"
        val ellW = paint.measureText(ellipsis)
        if (ellW >= maxWidth) return ""
        var low = 0
        var high = text.length
        while (low < high) {
            val mid = (low + high + 1) / 2
            if (paint.measureText(text, 0, mid) + ellW <= maxWidth) {
                low = mid
            } else {
                high = mid - 1
            }
        }
        return if (low <= 0) ellipsis else text.substring(0, low).trimEnd() + ellipsis
    }

    fun render(
        context: Context,
        root: JSONObject,
        widthDp: Float,
        heightDp: Float,
        size: WidgetSize
    ): Bitmap {
        val rawDensity = context.resources.displayMetrics.density.coerceIn(1.75f, 2.75f)
        var pxW = (widthDp * rawDensity).toInt().coerceAtLeast(220)
        var pxH = (heightDp * rawDensity).toInt().coerceAtLeast(220)

        // Cap total pixels safely (~460k px => ~1.8MB ARGB_8888) so RemoteViews Binder IPC never overflows
        val maxPixels = 460_000f
        if (pxW.toFloat() * pxH.toFloat() > maxPixels) {
            val ratio = sqrt(maxPixels / (pxW.toFloat() * pxH.toFloat()))
            pxW = (pxW * ratio).toInt().coerceAtLeast(200)
            pxH = (pxH * ratio).toInt().coerceAtLeast(200)
        }
        val u = pxW.toFloat() / widthDp // pixels per dp

        val bmp = Bitmap.createBitmap(pxW, pxH, Bitmap.Config.ARGB_8888)
        val canvas = Canvas(bmp)

        val isDark = root.optBoolean("isDark", true)
        val accent = parseColorSafe(root.optString("accentHex", "#60A5FA"), Color.parseColor("#60A5FA"))
        val mode = root.optString("mode", "timetable")
        val labels = root.optJSONObject("labels") ?: JSONObject()
        val headerTitle = root.optString("headerTitle", "Pergamen").ifBlank { "Pergamen" }

        val bgPrimary = if (isDark) Color.parseColor("#121720") else Color.parseColor("#F5F7FB")
        val bgSecondary = if (isDark) Color.parseColor("#18202C") else Color.parseColor("#FFFFFF")
        val textPrimary = if (isDark) Color.parseColor("#F3F6FA") else Color.parseColor("#111827")
        val textSecondary = if (isDark) Color.parseColor("#94A3B8") else Color.parseColor("#64748B")
        val rowBg = if (isDark) Color.argb(26, 255, 255, 255) else Color.argb(14, 15, 23, 42)
        val dividerColor = if (isDark) Color.argb(28, 255, 255, 255) else Color.argb(22, 15, 23, 42)

        val cornerR = 22f * u
        val cardRect = RectF(1f * u, 1f * u, pxW - 1f * u, pxH - 1f * u)

        // Card background gradient
        val bgPaint = Paint(Paint.ANTI_ALIAS_FLAG).apply {
            shader = LinearGradient(
                0f, 0f, pxW.toFloat(), pxH.toFloat(),
                bgSecondary, bgPrimary, Shader.TileMode.CLAMP
            )
        }
        canvas.drawRoundRect(cardRect, cornerR, cornerR, bgPaint)

        // Subtle accent ambient glow in top-left corner
        val glowPaint = Paint(Paint.ANTI_ALIAS_FLAG).apply {
            shader = LinearGradient(
                0f, 0f, pxW * 0.65f, pxH * 0.55f,
                withAlpha(accent, if (isDark) 34 else 22),
                Color.TRANSPARENT,
                Shader.TileMode.CLAMP
            )
        }
        canvas.drawRoundRect(cardRect, cornerR, cornerR, glowPaint)

        // Card border
        val borderPaint = Paint(Paint.ANTI_ALIAS_FLAG).apply {
            style = Paint.Style.STROKE
            strokeWidth = 1.15f * u
            color = withAlpha(accent, if (isDark) 64 else 52)
        }
        canvas.drawRoundRect(cardRect, cornerR, cornerR, borderPaint)

        val pad = (if (size == WidgetSize.SMALL) 12.5f else 14.5f) * u
        val left = pad
        val right = pxW - pad
        var y = pad

        // Header row
        val dotR = 3.6f * u
        val dotPaint = Paint(Paint.ANTI_ALIAS_FLAG).apply { color = accent }
        val headerPaint = Paint(Paint.ANTI_ALIAS_FLAG).apply {
            color = textSecondary
            textSize = (if (size == WidgetSize.SMALL) 10.5f else 11f) * u
            typeface = Typeface.create(Typeface.DEFAULT, Typeface.BOLD)
            letterSpacing = 0.04f
        }
        val headerStatPaint = Paint(Paint.ANTI_ALIAS_FLAG).apply {
            color = accent
            textSize = 11f * u
            typeface = Typeface.create(Typeface.DEFAULT, Typeface.BOLD)
        }

        val secondaryStat = computeSecondaryStat(root, mode, labels)
        var statWidth = 0f
        if (size != WidgetSize.SMALL && secondaryStat.isNotEmpty()) {
            statWidth = headerStatPaint.measureText(secondaryStat) + 8f * u
            canvas.drawText(
                secondaryStat,
                right - headerStatPaint.measureText(secondaryStat),
                y + 9.5f * u,
                headerStatPaint
            )
        }

        canvas.drawCircle(left + dotR, y + 6f * u, dotR, dotPaint)
        val titleStartX = left + dotR * 2f + 6f * u
        val maxHeaderW = (right - statWidth) - titleStartX
        val drawnHeader = ellipsize(headerTitle.uppercase(), headerPaint, maxHeaderW)
        canvas.drawText(drawnHeader, titleStartX, y + 9.5f * u, headerPaint)

        y += 17.5f * u
        val contentBottom = pxH - pad

        if (!root.has("mode")) {
            drawEmptyState(
                canvas,
                "Nyisd meg a Pergamen appot",
                left,
                y,
                right,
                contentBottom,
                textSecondary,
                u
            )
            return bmp
        }

        when (mode) {
            "avg_grades" -> drawAvgGrades(
                canvas, root, labels, size, left, y, right, contentBottom,
                accent, textPrimary, textSecondary, rowBg, dividerColor, u
            )
            "avg_grades_graph" -> drawGraphMode(
                canvas,
                value = root.optJSONObject("avgGraph")?.optDouble("current", 0.0) ?: 0.0,
                pointsJson = root.optJSONObject("avgGraph")?.optJSONArray("points"),
                noDataLabel = labels.optString("no_data", "Még nincs adat"),
                size = size,
                left = left, top = y, right = right, bottom = contentBottom,
                accent = accent, textPrimary = textPrimary, textSecondary = textSecondary,
                dividerColor = dividerColor, u = u
            )
            "subject_grades" -> drawSubjectGrades(
                canvas, root, labels, size, left, y, right, contentBottom,
                accent, textPrimary, textSecondary, rowBg, u
            )
            "subject_grades_graph" -> drawGraphMode(
                canvas,
                value = root.optJSONObject("subjectGrades")?.optDouble("subjectAvg", 0.0) ?: 0.0,
                pointsJson = root.optJSONObject("subjectGrades")?.optJSONArray("graphPoints"),
                noDataLabel = labels.optString("no_data", "Még nincs adat"),
                size = size,
                left = left, top = y, right = right, bottom = contentBottom,
                accent = accent, textPrimary = textPrimary, textSecondary = textSecondary,
                dividerColor = dividerColor, u = u
            )
            "upcoming_tests" -> drawUpcomingTests(
                canvas, root, labels, size, left, y, right, contentBottom,
                accent, textPrimary, textSecondary, rowBg, u
            )
            "recent_messages" -> drawRecentMessages(
                canvas, root, labels, size, left, y, right, contentBottom,
                accent, textPrimary, textSecondary, rowBg, u
            )
            "recent_absences" -> drawRecentAbsences(
                canvas, root, labels, size, left, y, right, contentBottom,
                accent, textPrimary, textSecondary, rowBg, u
            )
            else -> drawTimetable(
                canvas, root, labels, size, left, y, right, contentBottom,
                accent, textPrimary, textSecondary, rowBg, u
            )
        }

        return bmp
    }

    private fun computeSecondaryStat(root: JSONObject, mode: String, labels: JSONObject): String {
        return when (mode) {
            "avg_grades" -> {
                val cAvg = root.optJSONObject("avgGrades")?.optDouble("classAvg", 0.0) ?: 0.0
                if (cAvg > 0.0) "${labels.optString("class_avg", "Osztályátlag")}: ${String.format("%.2f", cAvg)}" else ""
            }
            "subject_grades" -> {
                val sAvg = root.optJSONObject("subjectGrades")?.optDouble("subjectAvg", 0.0) ?: 0.0
                if (sAvg > 0.0) String.format("%.2f", sAvg) else ""
            }
            else -> ""
        }
    }

    private fun drawEmptyState(
        canvas: Canvas,
        label: String,
        left: Float,
        top: Float,
        right: Float,
        bottom: Float,
        textSecondary: Int,
        u: Float
    ) {
        val p = Paint(Paint.ANTI_ALIAS_FLAG).apply {
            color = textSecondary
            textSize = 12f * u
            textAlign = Paint.Align.CENTER
        }
        val cx = (left + right) * 0.5f
        val cy = (top + bottom) * 0.5f + 4f * u
        canvas.drawText(ellipsize(label, p, right - left), cx, cy, p)
    }

    private fun drawPill(
        canvas: Canvas,
        text: String,
        rightEdge: Float,
        centerY: Float,
        pillColor: Int,
        textSizePx: Float,
        u: Float
    ): Float {
        val tp = Paint(Paint.ANTI_ALIAS_FLAG).apply {
            color = pillColor
            textSize = textSizePx
            typeface = Typeface.create(Typeface.DEFAULT, Typeface.BOLD)
        }
        val tw = tp.measureText(text)
        val padH = 6.5f * u
        val pillH = textSizePx + 7.5f * u
        val pillW = tw + padH * 2f
        val rect = RectF(rightEdge - pillW, centerY - pillH * 0.5f, rightEdge, centerY + pillH * 0.5f)
        val bp = Paint(Paint.ANTI_ALIAS_FLAG).apply { color = withAlpha(pillColor, 36) }
        canvas.drawRoundRect(rect, 7f * u, 7f * u, bp)
        val fm = tp.fontMetrics
        val textY = centerY - (fm.ascent + fm.descent) * 0.5f
        canvas.drawText(text, rect.left + padH, textY, tp)
        return pillW
    }

    private fun drawAvgGrades(
        canvas: Canvas,
        root: JSONObject,
        labels: JSONObject,
        size: WidgetSize,
        left: Float,
        top: Float,
        right: Float,
        bottom: Float,
        accent: Int,
        textPrimary: Int,
        textSecondary: Int,
        rowBg: Int,
        dividerColor: Int,
        u: Float
    ) {
        val obj = root.optJSONObject("avgGrades") ?: JSONObject()
        val overall = obj.optDouble("overall", 0.0)
        val classAvg = obj.optDouble("classAvg", 0.0)
        val subjects = obj.optJSONArray("subjects") ?: JSONArray()

        if (overall <= 0.0 && subjects.length() == 0) {
            drawEmptyState(canvas, labels.optString("no_data", "Még nincs adat"), left, top, right, bottom, textSecondary, u)
            return
        }

        val bigPaint = Paint(Paint.ANTI_ALIAS_FLAG).apply {
            color = accent
            textSize = (if (size == WidgetSize.SMALL) 30f else 34f) * u
            typeface = Typeface.create(Typeface.DEFAULT, Typeface.BOLD)
        }
        val subPaint = Paint(Paint.ANTI_ALIAS_FLAG).apply {
            color = textSecondary
            textSize = 10.5f * u
        }
        val namePaint = Paint(Paint.ANTI_ALIAS_FLAG).apply {
            color = textPrimary
            textSize = 11.5f * u
            typeface = Typeface.create(Typeface.DEFAULT, Typeface.BOLD)
        }

        val overallText = if (overall > 0.0) String.format("%.2f", overall) else "—"

        if (size == WidgetSize.MEDIUM) {
            // Two-column layout: hero average on left, top subjects on right
            val colSplit = left + (right - left) * 0.34f
            val centerLeftY = top + (bottom - top) * 0.44f
            canvas.drawText(overallText, left, centerLeftY + 8f * u, bigPaint)
            if (classAvg > 0.0) {
                val cLbl = "${labels.optString("class_avg", "Oszt.")}: ${String.format("%.2f", classAvg)}"
                canvas.drawText(ellipsize(cLbl, subPaint, colSplit - left - 6f * u), left, centerLeftY + 24f * u, subPaint)
            }
            val divPaint = Paint(Paint.ANTI_ALIAS_FLAG).apply {
                color = dividerColor
                strokeWidth = 1f * u
            }
            canvas.drawLine(colSplit, top + 4f * u, colSplit, bottom - 4f * u, divPaint)

            val listLeft = colSplit + 10f * u
            val maxRows = min(3, subjects.length())
            val rowH = if (maxRows > 0) (bottom - top) / maxRows.toFloat() else 0f
            for (i in 0 until maxRows) {
                val s = subjects.optJSONObject(i) ?: continue
                val cy = top + rowH * (i + 0.5f)
                val cHex = parseColorSafe(s.optString("colorHex"), accent)
                val avgStr = String.format("%.2f", s.optDouble("avg", 0.0))
                val pillW = drawPill(canvas, avgStr, right, cy, cHex, 10.5f * u, u)
                val nm = ellipsize(s.optString("name", ""), namePaint, (right - pillW - 6f * u) - listLeft)
                val fm = namePaint.fontMetrics
                canvas.drawText(nm, listLeft, cy - (fm.ascent + fm.descent) * 0.5f, namePaint)
            }
            return
        }

        // Small & Large vertical stack
        var curY = top + (if (size == WidgetSize.SMALL) 28f else 33f) * u
        canvas.drawText(overallText, left, curY, bigPaint)
        if (size == WidgetSize.SMALL && classAvg > 0.0) {
            curY += 13.5f * u
            val cLbl = "${labels.optString("class_avg", "Osztályátlag")}: ${String.format("%.2f", classAvg)}"
            canvas.drawText(ellipsize(cLbl, subPaint, right - left), left, curY, subPaint)
        }
        curY += 10f * u

        if (size == WidgetSize.LARGE) {
            val divPaint = Paint(Paint.ANTI_ALIAS_FLAG).apply {
                color = dividerColor
                strokeWidth = 1f * u
            }
            canvas.drawLine(left, curY, right, curY, divPaint)
            curY += 8f * u
        }

        val maxRows = if (size == WidgetSize.SMALL) min(2, subjects.length()) else min(6, subjects.length())
        if (maxRows <= 0) return
        val availH = (bottom - curY).coerceAtLeast(20f * u)
        val rowStep = (availH / maxRows.toFloat()).coerceAtMost(31f * u)

        for (i in 0 until maxRows) {
            val s = subjects.optJSONObject(i) ?: continue
            val cy = curY + rowStep * (i + 0.5f)
            if (size == WidgetSize.LARGE) {
                val rRect = RectF(left, cy - rowStep * 0.42f, right, cy + rowStep * 0.42f)
                canvas.drawRoundRect(rRect, 8f * u, 8f * u, Paint(Paint.ANTI_ALIAS_FLAG).apply { color = rowBg })
            }
            val rowPad = if (size == WidgetSize.LARGE) 8f * u else 0f
            val cHex = parseColorSafe(s.optString("colorHex"), accent)
            val avgStr = String.format("%.2f", s.optDouble("avg", 0.0))
            val pillW = drawPill(canvas, avgStr, right - rowPad, cy, cHex, 10.5f * u, u)
            val nm = ellipsize(s.optString("name", ""), namePaint, (right - rowPad - pillW - 6f * u) - (left + rowPad))
            val fm = namePaint.fontMetrics
            canvas.drawText(nm, left + rowPad, cy - (fm.ascent + fm.descent) * 0.5f, namePaint)
        }
    }

    private fun drawGraphMode(
        canvas: Canvas,
        value: Double,
        pointsJson: JSONArray?,
        noDataLabel: String,
        size: WidgetSize,
        left: Float,
        top: Float,
        right: Float,
        bottom: Float,
        accent: Int,
        textPrimary: Int,
        textSecondary: Int,
        dividerColor: Int,
        u: Float
    ) {
        val pts = mutableListOf<Float>()
        if (pointsJson != null) {
            for (i in 0 until pointsJson.length()) {
                val v = pointsJson.optDouble(i, Double.NaN)
                if (!v.isNaN() && v > 0.0) pts.add(v.toFloat())
            }
        }
        if (value <= 0.0 && pts.isEmpty()) {
            drawEmptyState(canvas, noDataLabel, left, top, right, bottom, textSecondary, u)
            return
        }

        val bigPaint = Paint(Paint.ANTI_ALIAS_FLAG).apply {
            color = textPrimary
            textSize = (if (size == WidgetSize.SMALL) 26f else 30f) * u
            typeface = Typeface.create(Typeface.DEFAULT, Typeface.BOLD)
        }
        val valText = if (value > 0.0) String.format("%.2f", value) else String.format("%.2f", pts.last())
        val valY = top + (if (size == WidgetSize.SMALL) 23f else 27f) * u
        canvas.drawText(valText, left, valY, bigPaint)

        if (pts.size >= 2) {
            val delta = pts.last() - pts.first()
            val sign = if (delta >= 0f) "+" else ""
            val deltaColor = if (delta >= 0f) Color.parseColor("#22C55E") else Color.parseColor("#EF4444")
            drawPill(canvas, "$sign${String.format("%.2f", delta)}", right, valY - 9f * u, deltaColor, 10.5f * u, u)
        }

        val chartTop = valY + 10f * u
        val chartBottom = bottom - 4f * u
        val chartLeft = left + 2f * u
        val chartRight = right - 4f * u
        if (chartBottom - chartTop < 18f * u) return

        // Subtle horizontal grid lines
        val gridPaint = Paint(Paint.ANTI_ALIAS_FLAG).apply {
            color = dividerColor
            strokeWidth = 1f * u
        }
        canvas.drawLine(chartLeft, chartTop, chartRight, chartTop, gridPaint)
        canvas.drawLine(chartLeft, (chartTop + chartBottom) * 0.5f, chartRight, (chartTop + chartBottom) * 0.5f, gridPaint)
        canvas.drawLine(chartLeft, chartBottom, chartRight, chartBottom, gridPaint)

        val drawPts = if (pts.size >= 2) pts else listOf(value.toFloat(), value.toFloat())
        var minV = drawPts.minOrNull() ?: 1f
        var maxV = drawPts.maxOrNull() ?: 5f
        if (maxV - minV < 0.35f) {
            minV -= 0.25f
            maxV += 0.25f
        }
        val span = (maxV - minV).coerceAtLeast(0.1f)
        val w = chartRight - chartLeft
        val h = chartBottom - chartTop

        val coords = drawPts.mapIndexed { idx, v ->
            val x = chartLeft + (idx.toFloat() / (drawPts.size - 1).toFloat()) * w
            val norm = ((v - minV) / span).coerceIn(0.04f, 0.96f)
            val y = chartBottom - norm * h
            Pair(x, y)
        }

        val linePath = Path()
        val fillPath = Path()
        linePath.moveTo(coords[0].first, coords[0].second)
        fillPath.moveTo(coords[0].first, chartBottom)
        fillPath.lineTo(coords[0].first, coords[0].second)

        for (i in 1 until coords.size) {
            val prev = coords[i - 1]
            val curr = coords[i]
            val midX = (prev.first + curr.first) * 0.5f
            linePath.cubicTo(midX, prev.second, midX, curr.second, curr.first, curr.second)
            fillPath.cubicTo(midX, prev.second, midX, curr.second, curr.first, curr.second)
        }
        fillPath.lineTo(coords.last().first, chartBottom)
        fillPath.close()

        val areaPaint = Paint(Paint.ANTI_ALIAS_FLAG).apply {
            style = Paint.Style.FILL
            shader = LinearGradient(
                0f, chartTop, 0f, chartBottom,
                withAlpha(accent, 92),
                withAlpha(accent, 4),
                Shader.TileMode.CLAMP
            )
        }
        canvas.drawPath(fillPath, areaPaint)

        val strokePaint = Paint(Paint.ANTI_ALIAS_FLAG).apply {
            style = Paint.Style.STROKE
            strokeWidth = 2.4f * u
            strokeCap = Paint.Cap.ROUND
            strokeJoin = Paint.Join.ROUND
            color = accent
        }
        canvas.drawPath(linePath, strokePaint)

        val lastPt = coords.last()
        canvas.drawCircle(lastPt.first, lastPt.second, 5.5f * u, Paint(Paint.ANTI_ALIAS_FLAG).apply {
            color = withAlpha(accent, 70)
        })
        canvas.drawCircle(lastPt.first, lastPt.second, 3.2f * u, Paint(Paint.ANTI_ALIAS_FLAG).apply {
            color = accent
        })
    }

    private fun drawSubjectGrades(
        canvas: Canvas,
        root: JSONObject,
        labels: JSONObject,
        size: WidgetSize,
        left: Float,
        top: Float,
        right: Float,
        bottom: Float,
        accent: Int,
        textPrimary: Int,
        textSecondary: Int,
        rowBg: Int,
        u: Float
    ) {
        val grades = root.optJSONObject("subjectGrades")?.optJSONArray("grades") ?: JSONArray()
        if (grades.length() == 0) {
            drawEmptyState(canvas, labels.optString("no_data", "Még nincs adat"), left, top, right, bottom, textSecondary, u)
            return
        }

        val maxRows = when (size) {
            WidgetSize.SMALL -> min(3, grades.length())
            WidgetSize.MEDIUM -> min(3, grades.length())
            WidgetSize.LARGE -> min(6, grades.length())
        }
        val rowStep = ((bottom - top) / maxRows.toFloat()).coerceAtMost(36f * u)

        val titlePaint = Paint(Paint.ANTI_ALIAS_FLAG).apply {
            color = textPrimary
            textSize = 11.5f * u
            typeface = Typeface.create(Typeface.DEFAULT, Typeface.BOLD)
        }
        val datePaint = Paint(Paint.ANTI_ALIAS_FLAG).apply {
            color = textSecondary
            textSize = 10f * u
        }

        for (i in 0 until maxRows) {
            val g = grades.optJSONObject(i) ?: continue
            val cy = top + rowStep * (i + 0.5f)
            val rRect = RectF(left, cy - rowStep * 0.42f, right, cy + rowStep * 0.42f)
            canvas.drawRoundRect(rRect, 9f * u, 9f * u, Paint(Paint.ANTI_ALIAS_FLAG).apply { color = rowBg })

            val cHex = parseColorSafe(g.optString("colorHex"), accent)
            val badgeS = 20f * u
            val badgeLeft = left + 6f * u
            val badgeRect = RectF(badgeLeft, cy - badgeS * 0.5f, badgeLeft + badgeS, cy + badgeS * 0.5f)
            canvas.drawRoundRect(badgeRect, 6f * u, 6f * u, Paint(Paint.ANTI_ALIAS_FLAG).apply {
                color = withAlpha(cHex, 44)
            })
            val gPaint = Paint(Paint.ANTI_ALIAS_FLAG).apply {
                color = cHex
                textSize = 12f * u
                typeface = Typeface.create(Typeface.DEFAULT, Typeface.BOLD)
                textAlign = Paint.Align.CENTER
            }
            val gFm = gPaint.fontMetrics
            canvas.drawText(
                g.optString("text", "${g.optInt("value", 5)}"),
                badgeRect.centerX(),
                cy - (gFm.ascent + gFm.descent) * 0.5f,
                gPaint
            )

            var rightLimit = right - 7f * u
            if (size != WidgetSize.SMALL) {
                val dt = g.optString("date", "")
                if (dt.isNotEmpty()) {
                    val dw = datePaint.measureText(dt)
                    val dFm = datePaint.fontMetrics
                    canvas.drawText(dt, rightLimit - dw, cy - (dFm.ascent + dFm.descent) * 0.5f, datePaint)
                    rightLimit -= (dw + 7f * u)
                }
            }

            val textStart = badgeRect.right + 7f * u
            val rawTitle = g.optString("title", "").ifBlank { g.optString("date", "Jegy") }
            val tFm = titlePaint.fontMetrics
            canvas.drawText(
                ellipsize(rawTitle, titlePaint, rightLimit - textStart),
                textStart,
                cy - (tFm.ascent + tFm.descent) * 0.5f,
                titlePaint
            )
        }
    }

    private fun drawUpcomingTests(
        canvas: Canvas,
        root: JSONObject,
        labels: JSONObject,
        size: WidgetSize,
        left: Float,
        top: Float,
        right: Float,
        bottom: Float,
        accent: Int,
        textPrimary: Int,
        textSecondary: Int,
        rowBg: Int,
        u: Float
    ) {
        val tests = root.optJSONArray("upcomingTests") ?: JSONArray()
        if (tests.length() == 0) {
            drawEmptyState(canvas, labels.optString("no_tests", "Nincs közelgő számonkérés"), left, top, right, bottom, textSecondary, u)
            return
        }

        val maxRows = when (size) {
            WidgetSize.SMALL -> min(2, tests.length())
            WidgetSize.MEDIUM -> min(3, tests.length())
            WidgetSize.LARGE -> min(6, tests.length())
        }
        val rowStep = ((bottom - top) / maxRows.toFloat()).coerceAtMost(42f * u)
        val subjPaint = Paint(Paint.ANTI_ALIAS_FLAG).apply {
            color = textPrimary
            textSize = 11.5f * u
            typeface = Typeface.create(Typeface.DEFAULT, Typeface.BOLD)
        }
        val descPaint = Paint(Paint.ANTI_ALIAS_FLAG).apply {
            color = textSecondary
            textSize = 10f * u
        }

        for (i in 0 until maxRows) {
            val t = tests.optJSONObject(i) ?: continue
            val cy = top + rowStep * (i + 0.5f)
            val rRect = RectF(left, cy - rowStep * 0.43f, right, cy + rowStep * 0.43f)
            canvas.drawRoundRect(rRect, 9f * u, 9f * u, Paint(Paint.ANTI_ALIAS_FLAG).apply { color = rowBg })

            val barLeft = left + 6f * u
            val barRect = RectF(barLeft, rRect.top + 5f * u, barLeft + 3f * u, rRect.bottom - 5f * u)
            canvas.drawRoundRect(barRect, 2f * u, 2f * u, Paint(Paint.ANTI_ALIAS_FLAG).apply { color = accent })

            val dt = t.optString("date", "")
            val pillW = if (dt.isNotEmpty()) drawPill(canvas, dt, right - 6f * u, cy, accent, 9.8f * u, u) else 0f
            val textLeft = barRect.right + 7f * u
            val maxW = (right - 6f * u - pillW - 6f * u) - textLeft

            val subj = ellipsize(t.optString("subject", ""), subjPaint, maxW)
            val topic = ellipsize(t.optString("title", ""), descPaint, maxW)
            if (rowStep >= 31f * u && topic.isNotEmpty()) {
                canvas.drawText(subj, textLeft, cy - 2f * u, subjPaint)
                canvas.drawText(topic, textLeft, cy + 10.5f * u, descPaint)
            } else {
                val fm = subjPaint.fontMetrics
                canvas.drawText(subj, textLeft, cy - (fm.ascent + fm.descent) * 0.5f, subjPaint)
            }
        }
    }

    private fun drawTimetable(
        canvas: Canvas,
        root: JSONObject,
        labels: JSONObject,
        size: WidgetSize,
        left: Float,
        top: Float,
        right: Float,
        bottom: Float,
        accent: Int,
        textPrimary: Int,
        textSecondary: Int,
        rowBg: Int,
        u: Float
    ) {
        val lessons = root.optJSONObject("timetable")?.optJSONArray("lessons") ?: JSONArray()
        if (lessons.length() == 0) {
            drawEmptyState(canvas, labels.optString("no_lessons", "Nincs tanóra"), left, top, right, bottom, textSecondary, u)
            return
        }

        val maxRows = when (size) {
            WidgetSize.SMALL -> min(3, lessons.length())
            WidgetSize.MEDIUM -> min(3, lessons.length())
            WidgetSize.LARGE -> min(7, lessons.length())
        }
        val rowStep = ((bottom - top) / maxRows.toFloat()).coerceAtMost(36f * u)
        val numPaint = Paint(Paint.ANTI_ALIAS_FLAG).apply {
            color = accent
            textSize = 11f * u
            typeface = Typeface.create(Typeface.DEFAULT, Typeface.BOLD)
        }
        val metaPaint = Paint(Paint.ANTI_ALIAS_FLAG).apply {
            color = textSecondary
            textSize = 10f * u
        }

        for (i in 0 until maxRows) {
            val l = lessons.optJSONObject(i) ?: continue
            val isCurrent = l.optBoolean("isCurrent", false)
            val isCancelled = l.optBoolean("cancelled", false)
            val cy = top + rowStep * (i + 0.5f)
            val rRect = RectF(left, cy - rowStep * 0.43f, right, cy + rowStep * 0.43f)

            val bgCol = if (isCurrent) withAlpha(accent, 42) else rowBg
            canvas.drawRoundRect(rRect, 8.5f * u, 8.5f * u, Paint(Paint.ANTI_ALIAS_FLAG).apply { color = bgCol })
            if (isCurrent) {
                canvas.drawRoundRect(rRect, 8.5f * u, 8.5f * u, Paint(Paint.ANTI_ALIAS_FLAG).apply {
                    style = Paint.Style.STROKE
                    strokeWidth = 1f * u
                    color = withAlpha(accent, 120)
                })
            }

            val numStr = l.optString("num", "•")
            val nFm = numPaint.fontMetrics
            val numX = left + 7f * u
            canvas.drawText(numStr, numX, cy - (nFm.ascent + nFm.descent) * 0.5f, numPaint)

            val subjPaint = Paint(Paint.ANTI_ALIAS_FLAG).apply {
                color = if (isCancelled) Color.parseColor("#EF4444") else textPrimary
                textSize = 11.5f * u
                typeface = Typeface.create(Typeface.DEFAULT, Typeface.BOLD)
                isStrikeThruText = isCancelled
            }

            var rightLimit = right - 7f * u
            val room = l.optString("room", "")
            val time = l.optString("time", "")
            val rightMeta = when {
                isCancelled && size != WidgetSize.SMALL -> labels.optString("cancelled", "Elmarad")
                size == WidgetSize.SMALL -> room.ifBlank { time.substringBefore("–") }
                else -> if (room.isNotBlank()) "$room • $time" else time
            }
            if (rightMeta.isNotEmpty()) {
                val mp = if (isCancelled && size != WidgetSize.SMALL) {
                    Paint(metaPaint).apply { color = Color.parseColor("#EF4444") }
                } else {
                    metaPaint
                }
                val clippedMeta = ellipsize(rightMeta, mp, (right - left) * (if (size == WidgetSize.SMALL) 0.34f else 0.45f))
                val mw = mp.measureText(clippedMeta)
                val mFm = mp.fontMetrics
                canvas.drawText(clippedMeta, rightLimit - mw, cy - (mFm.ascent + mFm.descent) * 0.5f, mp)
                rightLimit -= (mw + 6f * u)
            }

            val subjStartX = numX + 19f * u
            val sFm = subjPaint.fontMetrics
            canvas.drawText(
                ellipsize(l.optString("subject", ""), subjPaint, rightLimit - subjStartX),
                subjStartX,
                cy - (sFm.ascent + sFm.descent) * 0.5f,
                subjPaint
            )
        }
    }

    private fun drawRecentMessages(
        canvas: Canvas,
        root: JSONObject,
        labels: JSONObject,
        size: WidgetSize,
        left: Float,
        top: Float,
        right: Float,
        bottom: Float,
        accent: Int,
        textPrimary: Int,
        textSecondary: Int,
        rowBg: Int,
        u: Float
    ) {
        val msgs = root.optJSONArray("recentMessages") ?: JSONArray()
        if (msgs.length() == 0) {
            drawEmptyState(canvas, labels.optString("no_data", "Még nincs adat"), left, top, right, bottom, textSecondary, u)
            return
        }

        val maxRows = when (size) {
            WidgetSize.SMALL -> min(2, msgs.length())
            WidgetSize.MEDIUM -> min(3, msgs.length())
            WidgetSize.LARGE -> min(6, msgs.length())
        }
        val rowStep = ((bottom - top) / maxRows.toFloat()).coerceAtMost(42f * u)
        val titlePaint = Paint(Paint.ANTI_ALIAS_FLAG).apply {
            color = textPrimary
            textSize = 11.2f * u
            typeface = Typeface.create(Typeface.DEFAULT, Typeface.BOLD)
        }
        val subPaint = Paint(Paint.ANTI_ALIAS_FLAG).apply {
            color = textSecondary
            textSize = 9.8f * u
        }

        for (i in 0 until maxRows) {
            val m = msgs.optJSONObject(i) ?: continue
            val cy = top + rowStep * (i + 0.5f)
            val rRect = RectF(left, cy - rowStep * 0.43f, right, cy + rowStep * 0.43f)
            canvas.drawRoundRect(rRect, 9f * u, 9f * u, Paint(Paint.ANTI_ALIAS_FLAG).apply { color = rowBg })

            val dotX = left + 10f * u
            canvas.drawCircle(dotX, cy, 3.2f * u, Paint(Paint.ANTI_ALIAS_FLAG).apply { color = accent })

            val textX = dotX + 8f * u
            var rightLimit = right - 7f * u
            val dt = m.optString("date", "")
            if (size != WidgetSize.SMALL && dt.isNotEmpty()) {
                val dw = subPaint.measureText(dt)
                canvas.drawText(dt, rightLimit - dw, cy - 2f * u, subPaint)
                rightLimit -= (dw + 6f * u)
            }

            val subj = ellipsize(m.optString("subject", ""), titlePaint, rightLimit - textX)
            val sender = ellipsize(m.optString("sender", ""), subPaint, (right - 7f * u) - textX)
            if (rowStep >= 30f * u && sender.isNotEmpty()) {
                canvas.drawText(subj, textX, cy - 2f * u, titlePaint)
                canvas.drawText(sender, textX, cy + 10.5f * u, subPaint)
            } else {
                val fm = titlePaint.fontMetrics
                canvas.drawText(subj, textX, cy - (fm.ascent + fm.descent) * 0.5f, titlePaint)
            }
        }
    }

    private fun drawRecentAbsences(
        canvas: Canvas,
        root: JSONObject,
        labels: JSONObject,
        size: WidgetSize,
        left: Float,
        top: Float,
        right: Float,
        bottom: Float,
        accent: Int,
        textPrimary: Int,
        textSecondary: Int,
        rowBg: Int,
        u: Float
    ) {
        val obj = root.optJSONObject("recentAbsences") ?: JSONObject()
        val absCount = obj.optInt("absencesCount", 0)
        val delaysMin = obj.optInt("delaysMinutes", 0)
        val missesCount = obj.optInt("missesCount", 0)
        val items = obj.optJSONArray("items") ?: JSONArray()

        // Top 3 stat summary chips
        val chipGap = 5f * u
        val chipW = ((right - left) - chipGap * 2f) / 3f
        val chipH = (if (size == WidgetSize.SMALL) 28f else 30f) * u
        val chips = listOf(
            Triple("$absCount", labels.optString("absences_short", "Hiányzás"), accent),
            Triple("${delaysMin}p", labels.optString("delays_short", "Késés"), Color.parseColor("#F59E0B")),
            Triple("$missesCount", labels.optString("misses_short", "Hiány"), Color.parseColor("#FB923C"))
        )

        val numP = Paint(Paint.ANTI_ALIAS_FLAG).apply {
            textSize = 11.5f * u
            typeface = Typeface.create(Typeface.DEFAULT, Typeface.BOLD)
            textAlign = Paint.Align.CENTER
        }
        val lblP = Paint(Paint.ANTI_ALIAS_FLAG).apply {
            color = textSecondary
            textSize = 8.8f * u
            textAlign = Paint.Align.CENTER
        }

        for (idx in chips.indices) {
            val (valStr, lblStr, col) = chips[idx]
            val cLeft = left + idx * (chipW + chipGap)
            val rect = RectF(cLeft, top, cLeft + chipW, top + chipH)
            canvas.drawRoundRect(rect, 8f * u, 8f * u, Paint(Paint.ANTI_ALIAS_FLAG).apply {
                color = withAlpha(col, 28)
            })
            numP.color = col
            canvas.drawText(valStr, rect.centerX(), rect.top + 13f * u, numP)
            canvas.drawText(ellipsize(lblStr, lblP, chipW - 4f * u), rect.centerX(), rect.top + 24f * u, lblP)
        }

        val listTop = top + chipH + 7f * u
        if (items.length() == 0 || bottom - listTop < 18f * u) {
            if (items.length() == 0 && bottom - listTop >= 22f * u) {
                drawEmptyState(canvas, labels.optString("no_data", "Még nincs adat"), left, listTop, right, bottom, textSecondary, u)
            }
            return
        }

        val maxRows = when (size) {
            WidgetSize.SMALL -> min(2, items.length())
            WidgetSize.MEDIUM -> min(2, items.length())
            WidgetSize.LARGE -> min(5, items.length())
        }
        val rowStep = ((bottom - listTop) / maxRows.toFloat()).coerceAtMost(34f * u)
        val subjP = Paint(Paint.ANTI_ALIAS_FLAG).apply {
            color = textPrimary
            textSize = 11f * u
            typeface = Typeface.create(Typeface.DEFAULT, Typeface.BOLD)
        }

        for (i in 0 until maxRows) {
            val it = items.optJSONObject(i) ?: continue
            val cy = listTop + rowStep * (i + 0.5f)
            val rRect = RectF(left, cy - rowStep * 0.43f, right, cy + rowStep * 0.43f)
            canvas.drawRoundRect(rRect, 8f * u, 8f * u, Paint(Paint.ANTI_ALIAS_FLAG).apply { color = rowBg })

            val col = parseColorSafe(it.optString("colorHex"), Color.parseColor("#FB923C"))
            val badge = it.optString("badge", "")
            val pillW = if (badge.isNotEmpty()) drawPill(canvas, badge, right - 6f * u, cy, col, 9.4f * u, u) else 0f

            val textX = left + 7f * u
            val maxW = (right - 6f * u - pillW - 6f * u) - textX
            val fm = subjP.fontMetrics
            canvas.drawText(
                ellipsize(it.optString("subject", ""), subjP, maxW),
                textX,
                cy - (fm.ascent + fm.descent) * 0.5f,
                subjP
            )
        }
    }
}
