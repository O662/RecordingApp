package com.daynotes.day_notes

import android.app.KeyguardManager
import android.app.StatusBarManager
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.graphics.drawable.Icon
import android.os.Build
import android.os.Bundle
import android.view.WindowManager
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    companion object {
        const val EXTRA_QUICK_RECORD = "quick_record"
        private const val CHANNEL = "day_notes/launch"
    }

    private var channel: MethodChannel? = null

    /** A quick-record launch that Dart has not picked up yet. */
    private var quickRecordPending = false

    override fun onCreate(savedInstanceState: Bundle?) {
        // Only a fresh quick-record launch may show over the lock screen.
        quickRecordPending = savedInstanceState == null && isQuickRecord(intent)
        setLockScreenMode(quickRecordPending)
        super.onCreate(savedInstanceState)
    }

    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        setIntent(intent)
        if (isQuickRecord(intent)) {
            setLockScreenMode(true)
            val ch = channel
            if (ch != null) ch.invokeMethod("quickRecord", null) else quickRecordPending = true
        }
    }

    override fun onStop() {
        super.onStop()
        // Once the app leaves the screen (power button, home, lockAgain), it must
        // no longer be able to appear over the lock screen on its own.
        setLockScreenMode(false)
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        val ch = MethodChannel(flutterEngine.dartExecutor.binaryMessenger, CHANNEL)
        ch.setMethodCallHandler { call, result ->
            when (call.method) {
                "consumeQuickRecord" -> {
                    result.success(quickRecordPending)
                    quickRecordPending = false
                }
                "isLocked" -> result.success(keyguard().isKeyguardLocked)
                "requestUnlock" -> requestUnlock(result)
                "lockAgain" -> {
                    setLockScreenMode(false)
                    moveTaskToBack(true)
                    result.success(null)
                }
                "setKeepScreenOn" -> {
                    val flag = WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON
                    if (call.arguments == true) window.addFlags(flag) else window.clearFlags(flag)
                    result.success(null)
                }
                "addQuickTile" -> addQuickTile(result)
                else -> result.notImplemented()
            }
        }
        channel = ch
    }

    override fun cleanUpFlutterEngine(flutterEngine: FlutterEngine) {
        channel?.setMethodCallHandler(null)
        channel = null
        super.cleanUpFlutterEngine(flutterEngine)
    }

    private fun isQuickRecord(intent: Intent?): Boolean =
        intent?.getBooleanExtra(EXTRA_QUICK_RECORD, false) == true

    private fun keyguard(): KeyguardManager =
        getSystemService(Context.KEYGUARD_SERVICE) as KeyguardManager

    private fun setLockScreenMode(on: Boolean) {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O_MR1) {
            setShowWhenLocked(on)
            setTurnScreenOn(on)
        } else {
            @Suppress("DEPRECATION")
            val flags = WindowManager.LayoutParams.FLAG_SHOW_WHEN_LOCKED or
                WindowManager.LayoutParams.FLAG_TURN_SCREEN_ON
            if (on) window.addFlags(flags) else window.clearFlags(flags)
        }
    }

    /**
     * Asks the system to add the "Quick Note" tile to Quick Settings (Android 13+).
     * Replies "added", "already", "declined", "unsupported" or "error".
     */
    private fun addQuickTile(result: MethodChannel.Result) {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.TIRAMISU) {
            result.success("unsupported")
            return
        }
        try {
            val statusBar = getSystemService(StatusBarManager::class.java)
            statusBar.requestAddTileService(
                ComponentName(this, QuickNoteTileService::class.java),
                "Quick Note",
                Icon.createWithResource(this, R.drawable.ic_tile_mic),
                mainExecutor
            ) { code ->
                result.success(
                    when (code) {
                        StatusBarManager.TILE_ADD_REQUEST_RESULT_TILE_ADDED -> "added"
                        StatusBarManager.TILE_ADD_REQUEST_RESULT_TILE_ALREADY_ADDED -> "already"
                        StatusBarManager.TILE_ADD_REQUEST_RESULT_TILE_NOT_ADDED -> "declined"
                        else -> "error"
                    }
                )
            }
        } catch (e: Exception) {
            result.success("error")
        }
    }

    /** Shows the PIN / fingerprint prompt. Replies true once the phone is unlocked. */
    private fun requestUnlock(result: MethodChannel.Result) {
        val km = keyguard()
        if (!km.isKeyguardLocked) {
            result.success(true)
            return
        }
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.O) {
            result.success(false)
            return
        }
        var replied = false
        fun reply(ok: Boolean) {
            if (!replied) {
                replied = true
                result.success(ok)
            }
        }
        km.requestDismissKeyguard(this, object : KeyguardManager.KeyguardDismissCallback() {
            override fun onDismissSucceeded() = reply(true)
            override fun onDismissCancelled() = reply(false)
            override fun onDismissError() = reply(false)
        })
    }
}
