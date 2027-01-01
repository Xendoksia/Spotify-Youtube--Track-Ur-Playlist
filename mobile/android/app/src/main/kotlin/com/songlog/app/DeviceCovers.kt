package com.songlog.app

import android.content.Context
import android.graphics.Bitmap
import android.graphics.BitmapFactory
import android.media.MediaMetadata
import java.io.File
import java.util.concurrent.Executors
import kotlin.math.abs
import kotlin.math.roundToInt

/**
 * The album covers the music apps give with the song playing, kept on the phone so a played song's cover needs no
 * catalog, as the desktop app keeps the one Windows' media controls show (nowplaying.save_cover). One is kept for each
 * artist and album (or song, without an album), and only a square one, as a video's picture (YouTube's, a music video's
 * on YouTube Music) is not the record's. Each is listed in INDEX as artist, album, song and file, tab separated, and
 * Flutter (data/artwork.dart) finds them there by its own names for the album.
 */
object DeviceCovers {
    const val FOLDER = "device_covers"
    const val INDEX = "index.tsv"
    private const val SIZE = 500
    private const val SMALLEST = 100

    // Written one at a time, away from the recorder's thread
    private val writer = Executors.newSingleThreadExecutor()

    /** FNV-1a's 64 bit hash of a text's UTF-8 bytes, as hex: a file name for any name */
    fun hash(text: String): String {
        var found = -0x340d631b7bdddcdbL
        for (byte in text.toByteArray(Charsets.UTF_8)) {
            found = (found xor (byte.toLong() and 0xff)) * 0x100000001b3L
        }
        return java.lang.Long.toHexString(found).padStart(16, '0')
    }

    private fun plain(text: String) = text.replace(Regex("[\\t\\r\\n]+"), " ").trim()

    /** The file of an artist's album cover, or of the song's own without an album */
    private fun fileName(artist: String, album: String, title: String) = hash(
        PlayRecorder.textKey(artist) + "|" + PlayRecorder.textKey(album) + "|" +
            (if (album.isEmpty()) PlayRecorder.textKey(title) else "")
    ) + ".jpg"

    /**
     * The cover kept for a song played before, for the widget while the music app gives none (Spotify sends a paused
     * song's picture only once it plays): its album's, else one kept with the song's name, as the app's names for
     * the album may differ
     */
    fun find(context: Context, artist: String, album: String, title: String): Bitmap? {
        if (!CoverRule.allowed(context, artist, album, title)) return null
        val folder = File(context.filesDir, FOLDER)
        fun read(name: String): Bitmap? = try {
            File(folder, name).takeIf { it.exists() }?.let { BitmapFactory.decodeFile(it.path) }
        } catch (_: Exception) {
            null
        }
        read(fileName(artist, album, title))?.let { return it }
        val (artistKey, titleKey) = PlayRecorder.textKey(artist) to PlayRecorder.textKey(title)
        val line = try {
            File(folder, INDEX).takeIf { it.exists() }?.readLines()
        } catch (_: Exception) {
            null
        }?.map { it.split("\t") }?.lastOrNull {
            it.size == 4 && PlayRecorder.textKey(it[0]) == artistKey && PlayRecorder.textKey(it[2]) == titleKey
        } ?: return null
        return read(line[3])
    }

    fun keep(context: Context, metadata: MediaMetadata, artist: String, album: String, title: String) {
        // None kept while covers are off or this one is blocked (CoverRule)
        if (!CoverRule.allowed(context, artist, album, title)) return
        val picture = metadata.getBitmap(MediaMetadata.METADATA_KEY_ALBUM_ART)
            ?: metadata.getBitmap(MediaMetadata.METADATA_KEY_ART)
            ?: return
        if (picture.width < SMALLEST || abs(picture.width - picture.height) > picture.width / 20) return
        val name = fileName(artist, album, title)
        val folder = File(context.filesDir, FOLDER)
        if (File(folder, name).exists()) return
        // Copied here, as the app may recycle its picture once the song changes
        val side = minOf(SIZE, picture.width)
        val copy = try {
            Bitmap.createScaledBitmap(picture, side, (side.toFloat() * picture.height / picture.width).roundToInt(), true)
        } catch (_: Exception) {
            return
        }
        val line = listOf(artist, album, title, name).joinToString("\t") { plain(it) } + "\n"
        writer.execute {
            try {
                folder.mkdirs()
                val file = File(folder, name)
                if (file.exists()) return@execute
                val partial = File(folder, "$name.part")
                partial.outputStream().use { copy.compress(Bitmap.CompressFormat.JPEG, 88, it) }
                if (partial.renameTo(file)) File(folder, INDEX).appendText(line)
            } catch (_: Exception) {
                // A full disk or the like: the cover is looked up in the catalogs as before
            }
        }
    }
}
