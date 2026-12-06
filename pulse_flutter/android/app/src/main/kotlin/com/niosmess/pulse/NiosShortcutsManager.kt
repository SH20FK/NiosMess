package com.niosmess.pulse

import android.app.Person
import android.content.Context
import android.content.Intent
import android.content.LocusId
import android.content.pm.ShortcutInfo
import android.content.pm.ShortcutManager
import android.graphics.Bitmap
import android.graphics.Canvas
import android.graphics.Color
import android.graphics.Paint
import android.graphics.Rect
import android.graphics.Typeface
import android.graphics.drawable.Icon
import android.net.Uri
import android.os.Build

/**
 * Publishes up to 4 recent non-secret chats as Android Dynamic Shortcuts &
 * Direct Share targets (Android 7.1+ / 10+ Sharing Shortcuts) and clears them
 * immediately on logout so private chat titles never linger in the launcher.
 */
object NiosShortcutsManager {
    private const val SHARE_CATEGORY = "com.niosmess.pulse.category.CHAT_SHARE_TARGET"
    private const val MAX_SHORTCUTS = 4

    fun updateChatShortcuts(context: Context, chats: List<Map<*, *>>) {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.N_MR1) return
        val manager = context.getSystemService(ShortcutManager::class.java) ?: return
        val maxAllowed = manager.maxShortcutCountPerActivity.coerceAtLeast(1).coerceAtMost(MAX_SHORTCUTS)

        val shortcuts = mutableListOf<ShortcutInfo>()
        for ((index, raw) in chats.withIndex()) {
            if (shortcuts.size >= maxAllowed) break
            val chatId = (raw["chatId"] as? Number)?.toLong() ?: continue
            if (chatId <= 0L) continue
            val isSecret = raw["isSecret"] as? Boolean ?: false
            if (isSecret) continue

            val title = (raw["title"] as? String)?.trim().orEmpty()
            if (title.isEmpty()) continue
            val shortLabel = if (title.length > 18) "${title.take(17)}…" else title

            val intent = Intent(context, MainActivity::class.java).apply {
                action = Intent.ACTION_VIEW
                data = Uri.parse("niosmess://chat/$chatId")
                flags = Intent.FLAG_ACTIVITY_SINGLE_TOP or Intent.FLAG_ACTIVITY_CLEAR_TOP
                putExtra("nios_route", "/chat/$chatId")
            }

            val builder = ShortcutInfo.Builder(context, "chat_$chatId")
                .setShortLabel(shortLabel)
                .setLongLabel(title)
                .setIcon(buildMonogramIcon(title))
                .setIntent(intent)
                .setRank(index)
                .setCategories(setOf(SHARE_CATEGORY))

            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.P) {
                val person = Person.Builder()
                    .setName(title)
                    .setKey("nios_chat_$chatId")
                    .setImportant(true)
                    .build()
                builder.setPerson(person)
            }
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
                builder.setLongLived(true)
                builder.setLocusId(LocusId("chat_$chatId"))
            }

            shortcuts.add(builder.build())
        }

        try {
            manager.dynamicShortcuts = shortcuts
        } catch (_: Throwable) {}
    }

    fun clearShortcuts(context: Context) {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.N_MR1) return
        try {
            val manager = context.getSystemService(ShortcutManager::class.java) ?: return
            manager.removeAllDynamicShortcuts()
        } catch (_: Throwable) {}
    }

    private fun buildMonogramIcon(title: String): Icon {
        val size = 128
        val bitmap = Bitmap.createBitmap(size, size, Bitmap.Config.ARGB_8888)
        val canvas = Canvas(bitmap)

        // NiosMess brand forest circle background
        val bgPaint = Paint(Paint.ANTI_ALIAS_FLAG).apply {
            color = Color.parseColor("#1D4D3E")
            style = Paint.Style.FILL
        }
        canvas.drawCircle(size / 2f, size / 2f, size / 2f, bgPaint)

        val initial = title.firstOrNull { it.isLetterOrDigit() }?.uppercaseChar()?.toString() ?: "N"
        val textPaint = Paint(Paint.ANTI_ALIAS_FLAG).apply {
            color = Color.WHITE
            textSize = 56f
            typeface = Typeface.create(Typeface.DEFAULT, Typeface.BOLD)
            textAlign = Paint.Align.CENTER
        }
        val bounds = Rect()
        textPaint.getTextBounds(initial, 0, initial.length, bounds)
        val y = size / 2f - bounds.exactCenterY()
        canvas.drawText(initial, size / 2f, y, textPaint)

        return if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            Icon.createWithAdaptiveBitmap(bitmap)
        } else {
            Icon.createWithBitmap(bitmap)
        }
    }
}
