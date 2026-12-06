package com.niosmess.pulse

import android.app.PendingIntent
import android.appwidget.AppWidgetManager
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.content.res.ColorStateList
import android.os.Build
import android.view.View
import android.widget.RemoteViews
import org.json.JSONArray
import org.json.JSONObject

/**
 * Persists recent chat summaries and optional custom theme tint for both
 * Material You Home Screen widgets ([NiosRecentChatsWidgetProvider] 4x2 and
 * [NiosQuickContactsWidgetProvider] 4x1). Uses system Material You colors by
 * default and switches to custom seed tint when the user configures a custom
 * palette in NiosMess Appearance settings.
 */
object NiosWidgetStore {
    private const val PREFS_NAME = "nios_widgets_prefs"
    private const val KEY_CHATS_JSON = "chats_json"
    private const val KEY_TOTAL_UNREAD = "total_unread"
    private const val KEY_USE_SYSTEM_COLORS = "use_system_colors"
    private const val KEY_CUSTOM_ACCENT = "custom_accent"

    data class WidgetChat(
        val chatId: Long,
        val title: String,
        val preview: String,
        val unread: Int,
        val isSecret: Boolean,
    )

    fun saveAndRefresh(
        context: Context,
        chats: List<Map<*, *>>,
        totalUnread: Int,
        useSystemColors: Boolean,
        customAccentArgb: Int?,
    ) {
        val arr = JSONArray()
        for (raw in chats.take(4)) {
            val chatId = (raw["chatId"] as? Number)?.toLong() ?: continue
            if (chatId <= 0L) continue
            val isSecret = raw["isSecret"] as? Boolean ?: false
            val title = (raw["title"] as? String)?.trim().orEmpty()
            if (title.isEmpty()) continue
            val preview = if (isSecret) {
                "Секретное сообщение"
            } else {
                (raw["preview"] as? String)?.trim().orEmpty()
            }
            val unread = (raw["unread"] as? Number)?.toInt() ?: 0
            arr.put(
                JSONObject()
                    .put("chatId", chatId)
                    .put("title", title)
                    .put("preview", preview)
                    .put("unread", unread)
                    .put("isSecret", isSecret)
            )
        }

        val prefs = context.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
        prefs.edit()
            .putString(KEY_CHATS_JSON, arr.toString())
            .putInt(KEY_TOTAL_UNREAD, totalUnread.coerceAtLeast(0))
            .putBoolean(KEY_USE_SYSTEM_COLORS, useSystemColors)
            .apply {
                if (customAccentArgb != null) {
                    putInt(KEY_CUSTOM_ACCENT, customAccentArgb)
                } else {
                    remove(KEY_CUSTOM_ACCENT)
                }
            }
            .apply()

        refreshAllWidgets(context)
    }

    fun clearAndRefresh(context: Context) {
        context.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
            .edit()
            .clear()
            .apply()
        refreshAllWidgets(context)
    }

    fun refreshAllWidgets(context: Context) {
        val manager = AppWidgetManager.getInstance(context)
        val recentIds = manager.getAppWidgetIds(
            ComponentName(context, NiosRecentChatsWidgetProvider::class.java)
        )
        if (recentIds.isNotEmpty()) {
            for (id in recentIds) {
                manager.updateAppWidget(id, buildRecentChatsViews(context))
            }
        }
        val quickIds = manager.getAppWidgetIds(
            ComponentName(context, NiosQuickContactsWidgetProvider::class.java)
        )
        if (quickIds.isNotEmpty()) {
            for (id in quickIds) {
                manager.updateAppWidget(id, buildQuickContactsViews(context))
            }
        }
    }

    private fun readChats(context: Context): List<WidgetChat> {
        val raw = context.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
            .getString(KEY_CHATS_JSON, null) ?: return emptyList()
        return try {
            val arr = JSONArray(raw)
            val list = mutableListOf<WidgetChat>()
            for (i in 0 until arr.length()) {
                val obj = arr.optJSONObject(i) ?: continue
                list.add(
                    WidgetChat(
                        chatId = obj.optLong("chatId", 0L),
                        title = obj.optString("title", ""),
                        preview = obj.optString("preview", ""),
                        unread = obj.optInt("unread", 0),
                        isSecret = obj.optBoolean("isSecret", false),
                    )
                )
            }
            list
        } catch (_: Throwable) {
            emptyList()
        }
    }

    private fun customAccentIfConfigured(context: Context): Int? {
        val prefs = context.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
        if (prefs.getBoolean(KEY_USE_SYSTEM_COLORS, true)) return null
        if (!prefs.contains(KEY_CUSTOM_ACCENT)) return null
        return prefs.getInt(KEY_CUSTOM_ACCENT, 0)
    }

    private fun openRouteIntent(context: Context, route: String, requestCode: Int): PendingIntent {
        val intent = Intent(context, MainActivity::class.java).apply {
            flags = Intent.FLAG_ACTIVITY_SINGLE_TOP or Intent.FLAG_ACTIVITY_CLEAR_TOP
            putExtra("nios_route", route)
        }
        return PendingIntent.getActivity(
            context,
            requestCode,
            intent,
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
        )
    }

    private fun applyAccentTintIfCustom(views: RemoteViews, viewId: Int, customAccent: Int?) {
        if (customAccent != null && Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
            views.setColorStateList(viewId, "setBackgroundTintList", ColorStateList.valueOf(customAccent))
        }
    }

    fun buildRecentChatsViews(context: Context): RemoteViews {
        val views = RemoteViews(context.packageName, R.layout.widget_recent_chats)
        val chats = readChats(context)
        val prefs = context.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
        val totalUnread = prefs.getInt(KEY_TOTAL_UNREAD, 0)
        val customAccent = customAccentIfConfigured(context)

        views.setOnClickPendingIntent(
            R.id.widget_header,
            openRouteIntent(context, "/main/chats", 4100),
        )
        applyAccentTintIfCustom(views, R.id.widget_brand_dot, customAccent)

        if (totalUnread > 0) {
            views.setViewVisibility(R.id.widget_unread_pill, View.VISIBLE)
            views.setTextViewText(R.id.widget_unread_pill, "$totalUnread")
        } else {
            views.setViewVisibility(R.id.widget_unread_pill, View.GONE)
        }

        val rowIds = intArrayOf(R.id.chat_row_0, R.id.chat_row_1, R.id.chat_row_2)
        val avIds = intArrayOf(R.id.chat_av_0, R.id.chat_av_1, R.id.chat_av_2)
        val nameIds = intArrayOf(R.id.chat_name_0, R.id.chat_name_1, R.id.chat_name_2)
        val previewIds = intArrayOf(R.id.chat_preview_0, R.id.chat_preview_1, R.id.chat_preview_2)
        val badgeIds = intArrayOf(R.id.chat_badge_0, R.id.chat_badge_1, R.id.chat_badge_2)

        if (chats.isEmpty()) {
            views.setViewVisibility(R.id.widget_empty, View.VISIBLE)
            views.setOnClickPendingIntent(
                R.id.widget_empty,
                openRouteIntent(context, "/main/chats", 4101),
            )
            for (id in rowIds) views.setViewVisibility(id, View.GONE)
            return views
        }

        views.setViewVisibility(R.id.widget_empty, View.GONE)
        for (i in rowIds.indices) {
            if (i < chats.size) {
                val c = chats[i]
                views.setViewVisibility(rowIds[i], View.VISIBLE)
                val initial = c.title.firstOrNull { it.isLetterOrDigit() }?.uppercaseChar()?.toString() ?: "N"
                views.setTextViewText(avIds[i], initial)
                views.setTextViewText(nameIds[i], c.title)
                views.setTextViewText(previewIds[i], c.preview.ifEmpty { "Новое сообщение" })
                if (c.unread > 0) {
                    views.setViewVisibility(badgeIds[i], View.VISIBLE)
                    views.setTextViewText(badgeIds[i], if (c.unread > 99) "99+" else "${c.unread}")
                    applyAccentTintIfCustom(views, badgeIds[i], customAccent)
                } else {
                    views.setViewVisibility(badgeIds[i], View.GONE)
                }
                views.setOnClickPendingIntent(
                    rowIds[i],
                    openRouteIntent(context, "/chat/${c.chatId}", 4200 + i),
                )
            } else {
                views.setViewVisibility(rowIds[i], View.GONE)
            }
        }
        return views
    }

    fun buildQuickContactsViews(context: Context): RemoteViews {
        val views = RemoteViews(context.packageName, R.layout.widget_quick_contacts)
        val chats = readChats(context)
        val customAccent = customAccentIfConfigured(context)

        val slotIds = intArrayOf(R.id.quick_slot_0, R.id.quick_slot_1, R.id.quick_slot_2, R.id.quick_slot_3)
        val avIds = intArrayOf(R.id.quick_av_0, R.id.quick_av_1, R.id.quick_av_2, R.id.quick_av_3)
        val nameIds = intArrayOf(R.id.quick_name_0, R.id.quick_name_1, R.id.quick_name_2, R.id.quick_name_3)
        val badgeIds = intArrayOf(R.id.quick_badge_0, R.id.quick_badge_1, R.id.quick_badge_2, R.id.quick_badge_3)

        if (chats.isEmpty()) {
            views.setViewVisibility(R.id.quick_empty, View.VISIBLE)
            views.setOnClickPendingIntent(
                R.id.quick_empty,
                openRouteIntent(context, "/main/chats", 4300),
            )
            for (id in slotIds) views.setViewVisibility(id, View.GONE)
            return views
        }

        views.setViewVisibility(R.id.quick_empty, View.GONE)
        for (i in slotIds.indices) {
            if (i < chats.size) {
                val c = chats[i]
                views.setViewVisibility(slotIds[i], View.VISIBLE)
                val initial = c.title.firstOrNull { it.isLetterOrDigit() }?.uppercaseChar()?.toString() ?: "N"
                views.setTextViewText(avIds[i], initial)
                views.setTextViewText(nameIds[i], c.title)
                if (c.unread > 0) {
                    views.setViewVisibility(badgeIds[i], View.VISIBLE)
                    views.setTextViewText(badgeIds[i], if (c.unread > 99) "99+" else "${c.unread}")
                    applyAccentTintIfCustom(views, badgeIds[i], customAccent)
                } else {
                    views.setViewVisibility(badgeIds[i], View.GONE)
                }
                views.setOnClickPendingIntent(
                    slotIds[i],
                    openRouteIntent(context, "/chat/${c.chatId}", 4400 + i),
                )
            } else {
                views.setViewVisibility(slotIds[i], View.GONE)
            }
        }
        return views
    }
}
