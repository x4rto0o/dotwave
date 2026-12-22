package dev.ritm

import org.junit.Assert.*
import org.junit.Test

class WidgetGridTest {
    private val active = (1L..16L).toList()

    @Test fun neverRoundUpAPartialRow() {
        assertEquals(5,WidgetGrid.cells(75,3f,38,40))
        assertEquals(6,WidgetGrid.cells(76,3f,38,40))
        for (dp in 13..600) {
            val n = WidgetGrid.cells(dp,3f,38,40)
            assertTrue(n*38 <= dp*3)
        }
    }

    @Test fun squareGrowsInBothAxesAndShrinksBack() {
        fun grid(w:Int,h:Int) = WidgetGrid.arrange(w,h,true,listOf(5L),active)
        assertEquals(listOf(listOf(5L)), grid(148,148))
        assertEquals(listOf(listOf(5L)), grid(152,224))
        assertEquals(listOf(listOf(5L,1L)), grid(232,148))
        assertEquals(listOf(listOf(5L),listOf(1L)), grid(148,248))
        assertEquals(listOf(listOf(5L,1L),listOf(2L,3L)), grid(320,248))
        assertEquals(listOf(listOf(5L)), grid(148,148))
    }

    @Test fun wideGrowsAndKeepsPinnedOrder() {
        fun grid(w:Int,h:Int) = WidgetGrid.arrange(w,h,false,listOf(3L),active)
        assertEquals(listOf(listOf(3L)),grid(320,84))
        assertEquals(listOf(listOf(3L),listOf(1L)),grid(320,184))
        assertEquals(listOf(listOf(3L,1L)),grid(404,84))
        assertEquals(listOf(3L,1L,2L),grid(320,284).flatten())
        assertEquals(listOf(listOf(5L)),WidgetGrid.arrange(320,84,false,listOf(5L,3L,8L),active))
    }

    @Test fun emptyAndArchivedSelections() {
        assertTrue(WidgetGrid.arrange(320,84,false,listOf(8L),emptyList()).isEmpty())
        val grid = WidgetGrid.arrange(404,284,false,listOf(33L,3L,3L),listOf(1L,2L,3L))
        assertEquals(listOf(3L,1L,2L),grid.flatten())
        assertEquals(12,WidgetGrid.arrange(1200,1200,false,emptyList(),active).flatten().size)
    }

    @Test fun restorePinsAndIsolateStyles(){
        val pins=listOf(5L,3L,8L)
        assertEquals(pins,WidgetGrid.arrange(320,284,false,pins,active,false).flatten())
        assertTrue(WidgetGrid.arrange(320,84,false,pins,listOf(1L)).isEmpty())
        val dark=WidgetStyle.read(mapOf("theme" to "dark","opacity" to 4,"auto" to false))
        val light=WidgetStyle.read(mapOf("theme" to "light"))
        assertEquals(75,dark.opacity)
        assertTrue(light.auto)
        assertEquals(dark,WidgetStyle.read(dark.values()))
        assertTrue(WidgetStyle.keys(1).intersect(WidgetStyle.keys(2).toSet()).isEmpty())
        assertEquals(WidgetStyle(),WidgetStyle.read(emptyMap<String,Any>()))
    }

    @Test fun startOfPeriodAcrossYearAndLeapDay(){
        fun day(s:String)=java.time.LocalDate.parse(s).toEpochDay()
        assertEquals(day("2025-12-29"),WidgetGrid.periodStart(day("2026-01-01"),1,0))
        assertEquals(day("2026-01-01"),WidgetGrid.periodStart(day("2026-01-01"),2,0))
        assertEquals(day("2024-02-01"),WidgetGrid.periodStart(day("2024-02-29"),2,0))
        assertEquals(day("2024-02-28"),WidgetGrid.periodStart(day("2024-02-29"),2,day("2024-02-28")))
    }
}
