package com.example.expenser.widget

import android.content.Context
import android.graphics.Bitmap
import android.graphics.Canvas
import android.graphics.LinearGradient
import android.graphics.Paint
import android.graphics.Path
import android.graphics.RectF
import android.graphics.Shader
import android.graphics.Typeface
import com.example.expenser.R
import kotlin.math.max
import kotlin.math.min

/** Draws the widget charts as bitmaps, which RemoteViews can show on every Android version. */
object SpendingCharts {
    private val DAY_LABELS = listOf("M", "T", "W", "T", "F", "S", "S")

    /** Monday-to-Sunday bars with today highlighted and future days as flat stubs. */
    fun weekBars(context: Context, values: List<Double>, todayIndex: Int): Bitmap {
        val res = context.resources
        val density = res.displayMetrics.density
        val width = res.getDimensionPixelSize(R.dimen.widget_bars_width)
        val height = res.getDimensionPixelSize(R.dimen.widget_bars_height)
        val bitmap = Bitmap.createBitmap(width, height, Bitmap.Config.ARGB_8888)
        val canvas = Canvas(bitmap)

        val mint = context.getColor(R.color.widget_mint)
        val mintLight = context.getColor(R.color.widget_mint_light)
        val muted = context.getColor(R.color.widget_text_muted)

        val labelArea = 16 * density
        val glow = 6 * density
        val barTop = glow
        val barBottom = height - labelArea
        val slot = width / 7f
        val barWidth = min(slot * 0.6f, 16 * density)
        val radius = min(5 * density, barWidth / 2)
        val stub = 4 * density
        val peak = values.maxOrNull()?.takeIf { it > 0 } ?: 1.0

        val barPaint = Paint(Paint.ANTI_ALIAS_FLAG)
        val labelPaint = Paint(Paint.ANTI_ALIAS_FLAG).apply {
            textSize = 9.5f * density
            textAlign = Paint.Align.CENTER
            typeface = Typeface.create(Typeface.DEFAULT, Typeface.BOLD)
        }

        values.forEachIndexed { index, value ->
            val isToday = index == todayIndex
            val isFuture = index > todayIndex
            val barHeight =
                if (isFuture || value <= 0) stub
                else max(stub, ((value / peak) * (barBottom - barTop)).toFloat())
            val centerX = slot * index + slot / 2
            val rect = RectF(centerX - barWidth / 2, barBottom - barHeight, centerX + barWidth / 2, barBottom)

            barPaint.reset()
            barPaint.isAntiAlias = true
            if (isToday) {
                barPaint.shader = LinearGradient(0f, rect.top, 0f, rect.bottom, mintLight, mint, Shader.TileMode.CLAMP)
                barPaint.setShadowLayer(glow, 0f, 0f, withAlpha(mint, 0.5f))
            } else {
                barPaint.color = withAlpha(0xFFFFFFFF.toInt(), if (isFuture) 0.08f else 0.16f)
            }
            canvas.drawRoundRect(rect, radius, radius, barPaint)

            labelPaint.color = if (isToday) mint else muted
            canvas.drawText(DAY_LABELS[index], centerX, height - 3 * density, labelPaint)
        }
        return bitmap
    }

    /** A filled line through the last seven days, today marked with a dot. */
    fun sparkline(context: Context, values: List<Double>): Bitmap {
        val res = context.resources
        val density = res.displayMetrics.density
        val width = res.getDimensionPixelSize(R.dimen.widget_spark_width)
        val height = res.getDimensionPixelSize(R.dimen.widget_spark_height)
        val bitmap = Bitmap.createBitmap(width, height, Bitmap.Config.ARGB_8888)
        val canvas = Canvas(bitmap)
        val mint = context.getColor(R.color.widget_mint)

        val inset = 6 * density
        val peak = values.maxOrNull()?.takeIf { it > 0 } ?: 1.0
        val step = (width - inset * 2) / (values.size - 1).coerceAtLeast(1)
        val points = values.mapIndexed { index, value ->
            val x = inset + step * index
            val y = height - inset - ((value / peak) * (height - inset * 2)).toFloat()
            x to y
        }

        val line = Path().apply {
            points.forEachIndexed { index, (x, y) -> if (index == 0) moveTo(x, y) else lineTo(x, y) }
        }
        val fill = Path(line).apply {
            lineTo(points.last().first, height.toFloat())
            lineTo(points.first().first, height.toFloat())
            close()
        }

        canvas.drawPath(fill, Paint(Paint.ANTI_ALIAS_FLAG).apply {
            shader = LinearGradient(0f, 0f, 0f, height.toFloat(), withAlpha(mint, 0.45f), withAlpha(mint, 0f), Shader.TileMode.CLAMP)
        })
        canvas.drawPath(line, Paint(Paint.ANTI_ALIAS_FLAG).apply {
            style = Paint.Style.STROKE
            strokeWidth = 2.2f * density
            strokeJoin = Paint.Join.ROUND
            strokeCap = Paint.Cap.ROUND
            color = mint
        })
        val (lastX, lastY) = points.last()
        canvas.drawCircle(lastX, lastY, 3.5f * density, Paint(Paint.ANTI_ALIAS_FLAG).apply { color = mint })
        return bitmap
    }

    private fun withAlpha(color: Int, alpha: Float): Int =
        (color and 0x00FFFFFF) or ((alpha * 255).toInt() shl 24)
}
