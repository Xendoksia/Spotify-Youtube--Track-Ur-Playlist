package com.songlog.app

import android.content.Context
import android.graphics.Bitmap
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

    fun keep(context: Context, metadata: MediaMetadata, artist: String, album: String, title: String) {
        // None kept while covers are off or this one is blocked (CoverRule)
        if (!CoverRule.allowed(context, artist, album, title)) return
        val picture = metadata.getBitmap(MediaMetadata.METADATA_KEY_ALBUM_ART)
            ?: metadata.getBitmap(MediaMetadata.METADATA_KEY_ART)
            ?: return
        if (picture.width < SMALLEST || abs(picture.width - picture.height) > picture.width / 20) return
        val name = hash(
            PlayRecorder.textKey(artist) + "|" + PlayRecorder.textKey(album) + "|" +
                (if (album.isEmpty()) PlayRecorder.textKey(title) else "")
        ) + ".jpg"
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
