package com.niosmess.pulse

import android.content.ComponentName
import android.content.Context
import android.net.Uri
import android.os.Build
import android.os.Bundle
import android.telecom.Connection
import android.telecom.ConnectionRequest
import android.telecom.ConnectionService
import android.telecom.DisconnectCause
import android.telecom.PhoneAccount
import android.telecom.PhoneAccountHandle
import android.telecom.TelecomManager
import android.telecom.VideoProfile
import java.util.concurrent.ConcurrentHashMap

/**
 * Self-managed Android [ConnectionService] integrating NiosMess VoIP calls
 * with system Telecom (Bluetooth headset answer/hangup buttons, Android Auto,
 * WearOS, and graceful audio focus arbitration with cellular calls).
 */
class NiosTelecomConnectionService : ConnectionService() {
    companion object {
        private const val ACCOUNT_ID = "niosmess_voip_account"
        private const val EXTRA_ROOM_ID = "nios_room_id"
        private const val EXTRA_DISPLAY_NAME = "nios_display_name"
        private const val EXTRA_IS_VIDEO = "nios_is_video"

        private val activeConnections = ConcurrentHashMap<String, NiosTelecomConnection>()

        private fun accountHandle(context: Context): PhoneAccountHandle =
            PhoneAccountHandle(
                ComponentName(context.applicationContext, NiosTelecomConnectionService::class.java),
                ACCOUNT_ID,
            )

        fun ensurePhoneAccountRegistered(context: Context) {
            if (Build.VERSION.SDK_INT < Build.VERSION_CODES.O) return
            try {
                val tm = context.getSystemService(Context.TELECOM_SERVICE) as? TelecomManager ?: return
                val account = PhoneAccount.builder(accountHandle(context), "NiosMess")
                    .setCapabilities(PhoneAccount.CAPABILITY_SELF_MANAGED)
                    .build()
                tm.registerPhoneAccount(account)
            } catch (_: Throwable) {}
        }

        fun reportIncomingCall(context: Context, roomId: String, callerName: String, isVideo: Boolean) {
            if (Build.VERSION.SDK_INT < Build.VERSION_CODES.O || roomId.isBlank()) return
            try {
                ensurePhoneAccountRegistered(context)
                val tm = context.getSystemService(Context.TELECOM_SERVICE) as? TelecomManager ?: return
                val extras = Bundle().apply {
                    putString(EXTRA_ROOM_ID, roomId)
                    putString(EXTRA_DISPLAY_NAME, callerName)
                    putBoolean(EXTRA_IS_VIDEO, isVideo)
                    putInt(
                        TelecomManager.EXTRA_INCOMING_VIDEO_STATE,
                        if (isVideo) VideoProfile.STATE_BIDIRECTIONAL else VideoProfile.STATE_AUDIO_ONLY,
                    )
                }
                tm.addNewIncomingCall(accountHandle(context), extras)
            } catch (_: Throwable) {}
        }

        fun reportOutgoingCall(context: Context, roomId: String, calleeName: String, isVideo: Boolean) {
            if (Build.VERSION.SDK_INT < Build.VERSION_CODES.O || roomId.isBlank()) return
            try {
                ensurePhoneAccountRegistered(context)
                val tm = context.getSystemService(Context.TELECOM_SERVICE) as? TelecomManager ?: return
                val callExtras = Bundle().apply {
                    putString(EXTRA_ROOM_ID, roomId)
                    putString(EXTRA_DISPLAY_NAME, calleeName)
                    putBoolean(EXTRA_IS_VIDEO, isVideo)
                }
                val rootExtras = Bundle().apply {
                    putParcelable(TelecomManager.EXTRA_PHONE_ACCOUNT_HANDLE, accountHandle(context))
                    putBundle(TelecomManager.EXTRA_OUTGOING_CALL_EXTRAS, callExtras)
                    putInt(
                        TelecomManager.EXTRA_START_CALL_WITH_VIDEO_STATE,
                        if (isVideo) VideoProfile.STATE_BIDIRECTIONAL else VideoProfile.STATE_AUDIO_ONLY,
                    )
                }
                tm.placeCall(Uri.fromParts("nios", roomId, null), rootExtras)
            } catch (_: Throwable) {}
        }

        fun setCallActive(roomId: String) {
            activeConnections[roomId]?.setActive()
        }

        fun endCall(roomId: String) {
            val conn = activeConnections.remove(roomId) ?: return
            try {
                conn.setDisconnected(DisconnectCause(DisconnectCause.LOCAL))
                conn.destroy()
            } catch (_: Throwable) {}
        }

        fun endAllCalls() {
            val keys = activeConnections.keys.toList()
            for (k in keys) endCall(k)
        }
    }

    override fun onCreateIncomingConnection(
        connectionManagerPhoneAccount: PhoneAccountHandle?,
        request: ConnectionRequest?,
    ): Connection {
        return createConnection(request, incoming = true)
    }

    override fun onCreateOutgoingConnection(
        connectionManagerPhoneAccount: PhoneAccountHandle?,
        request: ConnectionRequest?,
    ): Connection {
        return createConnection(request, incoming = false)
    }

    private fun createConnection(request: ConnectionRequest?, incoming: Boolean): Connection {
        val extras = request?.extras
        val roomId = extras?.getString(EXTRA_ROOM_ID).orEmpty().ifEmpty { "nios_${System.currentTimeMillis()}" }
        val displayName = extras?.getString(EXTRA_DISPLAY_NAME).orEmpty().ifEmpty { "NiosMess" }
        val isVideo = extras?.getBoolean(EXTRA_IS_VIDEO, false) ?: false

        val connection = NiosTelecomConnection(roomId).apply {
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                connectionProperties = Connection.PROPERTY_SELF_MANAGED
            }
            connectionCapabilities = Connection.CAPABILITY_MUTE or Connection.CAPABILITY_SUPPORT_HOLD
            audioModeIsVoip = true
            setCallerDisplayName(displayName, TelecomManager.PRESENTATION_ALLOWED)
            setAddress(Uri.fromParts("nios", roomId, null), TelecomManager.PRESENTATION_ALLOWED)
            videoState = if (isVideo) VideoProfile.STATE_BIDIRECTIONAL else VideoProfile.STATE_AUDIO_ONLY
            if (incoming) {
                setRinging()
            } else {
                setDialing()
            }
        }
        activeConnections[roomId] = connection
        return connection
    }

    class NiosTelecomConnection(private val roomId: String) : Connection() {
        override fun onAnswer() {
            setActive()
        }

        override fun onReject() {
            activeConnections.remove(roomId)
            setDisconnected(DisconnectCause(DisconnectCause.REJECTED))
            destroy()
        }

        override fun onDisconnect() {
            activeConnections.remove(roomId)
            setDisconnected(DisconnectCause(DisconnectCause.LOCAL))
            destroy()
        }

        override fun onAbort() {
            activeConnections.remove(roomId)
            setDisconnected(DisconnectCause(DisconnectCause.CANCELED))
            destroy()
        }

        override fun onHold() {
            setOnHold()
        }

        override fun onUnhold() {
            setActive()
        }
    }
}
