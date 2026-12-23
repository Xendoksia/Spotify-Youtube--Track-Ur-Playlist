package com.songlog.app

import org.junit.Assert.assertEquals
import org.junit.Test

class DeviceCoversTest {
    @Test
    fun fileNamesAreFnv1a64() {
        // The algorithm's own test values
        assertEquals("cbf29ce484222325", DeviceCovers.hash(""))
        assertEquals("af63dc4c8601ec8c", DeviceCovers.hash("a"))
        assertEquals("85944171f73967e8", DeviceCovers.hash("foobar"))
        // Any name gives a plain file name
        assertEquals(16, DeviceCovers.hash("linkin park|meteora (bonus edition)|").length)
    }
}
