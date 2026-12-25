package com.songlog.app

import android.content.Context
import android.graphics.Bitmap
import android.graphics.BitmapFactory
import android.graphics.Canvas
import android.graphics.ColorMatrix
import android.graphics.ColorMatrixColorFilter
import android.graphics.LinearGradient
import android.graphics.Paint
import android.graphics.Path
import android.graphics.PorterDuff
import android.graphics.PorterDuffXfermode
import android.graphics.Rect
import android.graphics.RectF
import android.graphics.Shader
import android.graphics.Typeface
import android.text.TextPaint
import org.json.JSONArray
import org.json.JSONObject
import java.io.File
import java.util.Locale
import kotlin.math.abs
import kotlin.math.ln
import kotlin.math.max
import kotlin.math.min
import kotlin.math.roundToInt

/**
 * A layout's home screen widget as one picture (ROADMAP "WİDGET TEMA PLANI v2"): the chrome the app drew for the
 * widget's size, the song's cover laid where the recipe says, the pictures over it and lit while a song plays, today's
 * slices from the bars' pieces and each word in the layout's own letters, cut or shrunk to its place. The app's
 * lib/widgets/home_widget/spec.dart paintComposition draws the same for its tests and previews: change both together.
 */
object WidgetPicture {
    // The app's fonts are in its Flutter assets
    private const val ASSETS = "flutter_assets/"

    private val typefaces = mutableMapOf<String, Typeface>()
    private val pictures = mutableMapOf<String, Pair<Long, Bitmap>>()

    private fun typeface(context: Context, asset: String): Typeface = typefaces.getOrPut(asset) {
        try {
            Typeface.createFromAsset(context.assets, ASSETS + asset)
        } catch (_: Exception) {
            Typeface.DEFAULT
        }
    }

    /** A picture file the app saved, read once and again only when the file changed */
    private fun picture(path: String): Bitmap? {
        if (path.isEmpty()) return null
        val file = File(path)
        if (!file.exists()) return null
        pictures[path]?.let { (stamp, bitmap) -> if (stamp == file.lastModified()) return bitmap }
        val bitmap = BitmapFactory.decodeFile(path) ?: return null
        // Only the current look's pictures are kept
        if (pictures.size > 12) pictures.clear()
        pictures[path] = file.lastModified() to bitmap
        return bitmap
    }

    /** The recipe for a widget of [kind] [width] x [height] dp: the same kind, the nearest in shape, then in size */
    fun pick(designs: JSONArray, kind: String, width: Int, height: Int): JSONObject? {
        var best: JSONObject? = null
        var score = Double.MAX_VALUE
        for (index in 0 until designs.length()) {
            val design = designs.optJSONObject(index) ?: continue
            if (design.optString("kind") != kind) continue
            val (w, h) = design.optDouble("w") to design.optDouble("h")
            val found = if (width <= 0 || height <= 0) index.toDouble()
                else abs(ln((w / h) / (width.toDouble() / height))) * 10 + abs(w - width) / w + abs(h - height) / h
            if (found < score) {
                score = found
                best = design
            }
        }
        return best
    }

    /**
     * The widget drawn from [design] with [words] (WidgetState.words), [names] the ids holding a song's or an
     * artist's own name (cased without the app's language), the slices of today and the cover while a song is shown
     */
    fun draw(context: Context, design: JSONObject, words: Map<String, String>, names: Set<String>, language: String,
             playing: Boolean, song: Boolean, slices: List<Int>, cover: Bitmap?): Bitmap? {
        val chrome = picture(design.optString("chrome")) ?: return null
        val out = chrome.copy(Bitmap.Config.ARGB_8888, true)
        val canvas = Canvas(out)
        val w = design.optDouble("w").toFloat()
        val h = design.optDouble("h").toFloat()
        val s = out.width / w
        val ratio = design.optDouble("ratio", s.toDouble()).toFloat()
        val whole = RectF(0f, 0f, w * s, h * s)
        val smooth = Paint(Paint.ANTI_ALIAS_FLAG or Paint.FILTER_BITMAP_FLAG)
        design.optJSONObject("cover")?.let { spot -> if (song && cover != null) cover(canvas, spot, cover, s) }
        picture(design.optString("top"))?.let { canvas.drawBitmap(it, null, whole, smooth) }
        if (playing) picture(design.optString("live"))?.let { canvas.drawBitmap(it, null, whole, smooth) }
        design.optJSONObject("bars")?.let { bars ->
            picture(design.optString("sheet"))?.let { sheet -> bars(canvas, bars, sheet, slices, s, ratio) }
        }
        val texts = design.optJSONArray("texts") ?: JSONArray()
        for (index in 0 until texts.length()) {
            val spot = texts.optJSONObject(index) ?: continue
            val id = spot.optString("id")
            val text = words[id] ?: continue
            val color = if (playing && spot.has("active")) spot.optInt("active") else spot.optInt("color")
            text(context, canvas, spot, text, color, if (id in names) Locale.ROOT else Locale.forLanguageTag(language), s)
        }
        return out
    }

    private fun box(spot: JSONObject, s: Float) = RectF(
        spot.optDouble("x").toFloat() * s, spot.optDouble("y").toFloat() * s,
        (spot.optDouble("x") + spot.optDouble("w")).toFloat() * s, (spot.optDouble("y") + spot.optDouble("h")).toFloat() * s,
    )

    private fun cover(canvas: Canvas, spot: JSONObject, cover: Bitmap, s: Float) {
        val box = box(spot, s)
        val pixels = spot.optInt("pixels")
        val source = if (pixels > 0) Bitmap.createScaledBitmap(cover, pixels, pixels, true) else cover
        val paint = Paint(Paint.ANTI_ALIAS_FLAG).apply { isFilterBitmap = pixels == 0 }
        if (spot.optBoolean("mono")) {
            // Grey with more contrast, as a photocopy
            val k = 1.35f
            val o = -0.175f * 255
            paint.colorFilter = ColorMatrixColorFilter(ColorMatrix(floatArrayOf(
                0.2126f * k, 0.7152f * k, 0.0722f * k, 0f, o,
                0.2126f * k, 0.7152f * k, 0.0722f * k, 0f, o,
                0.2126f * k, 0.7152f * k, 0.0722f * k, 0f, o,
                0f, 0f, 0f, 1f, 0f,
            )))
        }
        canvas.save()
        canvas.rotate(spot.optDouble("angle").toFloat(), box.centerX(), box.centerY())
        canvas.save()
        val clip = Path()
        if (spot.optBoolean("circle")) clip.addOval(box, Path.Direction.CW)
        else spot.optDouble("r").toFloat().let { r -> clip.addRoundRect(box, r * s, r * s, Path.Direction.CW) }
        canvas.clipPath(clip)
        canvas.drawBitmap(source, null, box, paint)
        canvas.restore()
        val reflection = spot.optDouble("reflection").toFloat() * s
        if (reflection > 0) {
            val top = box.bottom + spot.optDouble("reflectionGap", 2.0).toFloat() * s
            val area = RectF(box.left, top, box.right, top + reflection)
            canvas.saveLayer(area, null)
            canvas.clipRect(area)
            canvas.save()
            canvas.translate(0f, top * 2 + box.height())
            canvas.scale(1f, -1f)
            canvas.drawBitmap(source, null, RectF(box.left, top, box.right, top + box.height()), paint)
            canvas.restore()
            val alpha = (spot.optDouble("reflectionAlpha", 0.3) * 255).roundToInt().coerceIn(0, 255)
            canvas.drawRect(area, Paint().apply {
                shader = LinearGradient(0f, area.top, 0f, area.bottom, (alpha shl 24) or 0xFFFFFF, 0, Shader.TileMode.CLAMP)
                xfermode = PorterDuffXfermode(PorterDuff.Mode.DST_IN)
            })
            canvas.restore()
        }
        canvas.restore()
    }

    private fun piece(bars: JSONObject, name: String, ratio: Float): Rect? {
        val rect = bars.optJSONArray(name) ?: return null
        val (x, y, w, h) = List(4) { rect.optDouble(it).toFloat() * ratio }
        return Rect(x.roundToInt(), y.roundToInt(), (x + w).roundToInt(), (y + h).roundToInt())
    }

    private fun bars(canvas: Canvas, bars: JSONObject, sheet: Bitmap, slices: List<Int>, s: Float, ratio: Float) {
        val (left, width, gap) = Triple(bars.optDouble("x").toFloat(), bars.optDouble("w").toFloat(), bars.optDouble("gap").toFloat())
        val bottom = (bars.optDouble("y") + bars.optDouble("h")).toFloat()
        val capH = bars.optDouble("capH").toFloat()
        val emptyH = bars.optDouble("emptyH").toFloat()
        val fullH = bars.optDouble("h").toFloat() - capH
        val step = bars.optDouble("step").toFloat()
        val least = bars.optDouble("min").toFloat()
        val crop = bars.optString("mode") != "stretch"
        val barW = (width - gap * (slices.size - 1)) / slices.size
        val most = max(1, slices.maxOrNull() ?: 0)
        val paint = Paint(Paint.ANTI_ALIAS_FLAG or Paint.FILTER_BITMAP_FLAG)
        fun dst(l: Float, t: Float, r: Float, b: Float) = RectF(l * s, t * s, r * s, b * s)
        for ((index, count) in slices.withIndex()) {
            val x = left + index * (barW + gap)
            if (count == 0) {
                piece(bars, "empty", ratio)?.let { canvas.drawBitmap(sheet, it, dst(x, bottom - emptyH, x + barW, bottom), paint) }
                continue
            }
            val peak = count == most
            var tall = least + (fullH - least) * count / most
            if (step > 0) tall = max(step, (tall / step).roundToInt() * step)
            tall = min(tall, fullH)
            piece(bars, if (peak) "peak" else "full", ratio)?.let { full ->
                val source = if (crop) Rect(full.left, (full.bottom - tall * ratio).roundToInt(), full.right, full.bottom) else full
                canvas.drawBitmap(sheet, source, dst(x, bottom - tall, x + barW, bottom), paint)
            }
            piece(bars, if (peak) "peakCap" else "cap", ratio)?.let {
                canvas.drawBitmap(sheet, it, dst(x, bottom - tall - capH, x + barW, bottom - tall), paint)
            }
        }
    }

    private fun cased(text: String, case: String, locale: Locale): String = when (case) {
        "upper" -> text.uppercase(locale)
        "lower" -> text.lowercase(locale)
        "sentence" -> if (text.isEmpty()) text else text.substring(0, 1).uppercase(locale) + text.substring(1).lowercase(locale)
        else -> text
    }

    /** [text] cut to [width] with an ellipsis, as the app's previews cut it */
    private fun fit(text: String, paint: TextPaint, width: Float): String {
        if (paint.measureText(text) <= width) return text
        var cut = text
        while (cut.isNotEmpty() && paint.measureText(cut.trimEnd() + "…") > width) cut = cut.dropLast(1)
        return cut.trimEnd() + "…"
    }

    /** [text] on at most two lines of [width], word by word, the second cut with an ellipsis */
    private fun wrap(text: String, paint: TextPaint, width: Float): List<String> {
        val words = text.split(" ")
        var first = ""
        var index = 0
        while (index < words.size) {
            val next = if (first.isEmpty()) words[index] else "$first ${words[index]}"
            if (paint.measureText(next) > width && first.isNotEmpty()) break
            first = next
            index++
        }
        if (paint.measureText(first) > width) return listOf(fit(first, paint, width))
        val rest = words.drop(index).joinToString(" ")
        return if (rest.isEmpty()) listOf(first) else listOf(first, fit(rest, paint, width))
    }

    private fun text(context: Context, canvas: Canvas, spot: JSONObject, raw: String, color: Int, locale: Locale, s: Float) {
        val text = cased(raw, spot.optString("case"), locale)
        if (text.isEmpty()) return
        val box = box(spot, s)
        val size0 = spot.optDouble("size").toFloat()
        val floor = spot.optDouble("min", size0.toDouble()).toFloat()
        val cells = spot.optJSONObject("cells")
        val lines = spot.optInt("lines", 1)
        val paint = TextPaint(Paint.ANTI_ALIAS_FLAG or Paint.SUBPIXEL_TEXT_FLAG).apply {
            typeface = typeface(context, spot.optString("font"))
            letterSpacing = spot.optDouble("spacing").toFloat()
            this.color = color
        }
        var size = size0
        paint.textSize = size * s
        if (cells == null && lines == 1) {
            while (size > floor && paint.measureText(text) > box.width()) {
                size = max(floor, size - 0.5f)
                paint.textSize = size * s
            }
        }
        val scale = size / size0
        val base0 = spot.optDouble("base").toFloat()
        val line0 = spot.optDouble("line").toFloat()
        val base = (base0 * scale + line0 * (1 - scale) / 2) * s
        val line = line0 * scale * s
        canvas.save()
        canvas.rotate(spot.optDouble("angle").toFloat(), box.centerX(), box.centerY())
        if (cells != null) {
            val cellW = cells.optDouble("w").toFloat() * s
            val cellH = cells.optDouble("h").toFloat() * s
            val cellGap = cells.optDouble("gap").toFloat() * s
            val r = cells.optDouble("r").toFloat() * s
            val count = ((box.width() + cellGap) / (cellW + cellGap)).toInt()
            val letters = text.uppercase(locale).codePoints().toArray().map { String(Character.toChars(it)) }
            val flap = Paint(Paint.ANTI_ALIAS_FLAG)
            for (k in 0 until count) {
                val cell = RectF(box.left + k * (cellW + cellGap), box.top, box.left + k * (cellW + cellGap) + cellW, box.top + cellH)
                flap.color = cells.optInt("top")
                canvas.drawPath(Path().apply {
                    addRoundRect(RectF(cell.left, cell.top, cell.right, cell.centerY()), floatArrayOf(r, r, r, r, 0f, 0f, 0f, 0f), Path.Direction.CW)
                }, flap)
                flap.color = cells.optInt("bottom")
                canvas.drawPath(Path().apply {
                    addRoundRect(RectF(cell.left, cell.centerY(), cell.right, cell.bottom), floatArrayOf(0f, 0f, 0f, 0f, r, r, r, r), Path.Direction.CW)
                }, flap)
                if (k < letters.size) {
                    val letter = letters[k]
                    canvas.drawText(letter, cell.centerX() - paint.measureText(letter) / 2, cell.top + (cellH - line) / 2 + base, paint)
                }
                flap.color = cells.optInt("split")
                canvas.drawRect(cell.left, cell.centerY() - 0.5f * s, cell.right, cell.centerY() + 0.5f * s, flap)
            }
            canvas.restore()
            return
        }
        val rows = if (lines > 1) wrap(text, paint, box.width()) else listOf(fit(text, paint, box.width()))
        val shadows = spot.optJSONArray("shadows") ?: JSONArray()
        val gradient = spot.optJSONArray("gradient")
        for ((index, row) in rows.withIndex()) {
            val width = paint.measureText(row)
            val x = when (spot.optInt("align")) {
                1 -> box.left + (box.width() - width) / 2
                2 -> box.right - width
                else -> box.left
            }
            val y = box.top + base + index * line
            // A sharp shadow is the words again in its color, a soft one a glow under them
            for (k in 0 until min(2, shadows.length())) {
                val shadow = shadows.optJSONObject(k) ?: continue
                val blur = shadow.optDouble("blur").toFloat()
                val (dx, dy) = shadow.optDouble("dx").toFloat() * s to shadow.optDouble("dy").toFloat() * s
                if (blur <= 0.5f) {
                    paint.color = shadow.optInt("color")
                    canvas.drawText(row, x + dx, y + dy, paint)
                } else {
                    paint.color = color
                    paint.setShadowLayer(blur * s, dx, dy, shadow.optInt("color"))
                    canvas.drawText(row, x, y, paint)
                    paint.clearShadowLayer()
                }
            }
            if (spot.has("stroke")) {
                paint.style = Paint.Style.STROKE
                paint.strokeWidth = spot.optDouble("strokeWidth").toFloat() * s
                paint.strokeJoin = Paint.Join.ROUND
                paint.color = spot.optInt("stroke")
                canvas.drawText(row, x, y, paint)
                paint.style = Paint.Style.FILL
            }
            paint.color = color
            if (gradient != null && gradient.length() >= 2) {
                paint.shader = LinearGradient(0f, box.top, 0f, box.top + line,
                    IntArray(gradient.length()) { gradient.optInt(it) }, null, Shader.TileMode.CLAMP)
            }
            canvas.drawText(row, x, y, paint)
            paint.shader = null
        }
        canvas.restore()
    }
}
