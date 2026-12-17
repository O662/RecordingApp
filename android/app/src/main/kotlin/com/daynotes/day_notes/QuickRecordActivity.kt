package com.daynotes.day_notes

import android.app.Activity
import android.content.Intent
import android.os.Bundle

/**
 * Invisible trampoline behind the "Quick Note" launcher icon.
 *
 * It is declared with showWhenLocked, so launching it from the lock screen
 * does not ask for an unlock. It forwards to MainActivity with
 * [MainActivity.EXTRA_QUICK_RECORD] and finishes immediately.
 */
class QuickRecordActivity : Activity() {
    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        val intent = Intent(this, MainActivity::class.java).apply {
            putExtra(MainActivity.EXTRA_QUICK_RECORD, true)
            addFlags(
                Intent.FLAG_ACTIVITY_NEW_TASK or
                    Intent.FLAG_ACTIVITY_CLEAR_TOP or
                    Intent.FLAG_ACTIVITY_SINGLE_TOP
            )
        }
        startActivity(intent)
        finish()
        @Suppress("DEPRECATION")
        overridePendingTransition(0, 0)
    }
}
