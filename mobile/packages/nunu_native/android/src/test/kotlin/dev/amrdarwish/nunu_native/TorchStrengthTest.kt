package dev.amrdarwish.nunu_native

import org.junit.Assert.assertEquals
import org.junit.Test

class TorchStrengthTest {
    @Test
    fun mapsTheAskedShareOntoTheCameraSteps() {
        assertEquals(1, torchStrengthLevel(0.05, 2))
        assertEquals(1, torchStrengthLevel(0.5, 2))
        assertEquals(2, torchStrengthLevel(1.0, 2))
        assertEquals(1, torchStrengthLevel(0.05, 45))
        assertEquals(22, torchStrengthLevel(0.5, 45))
        assertEquals(45, torchStrengthLevel(1.0, 45))
    }
}
