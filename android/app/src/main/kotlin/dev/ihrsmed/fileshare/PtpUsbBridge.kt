package dev.ihrsmed.fileshare

import android.app.PendingIntent
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.content.IntentFilter
import android.hardware.usb.UsbConstants
import android.hardware.usb.UsbDevice
import android.hardware.usb.UsbDeviceConnection
import android.hardware.usb.UsbEndpoint
import android.hardware.usb.UsbInterface
import android.hardware.usb.UsbManager
import android.os.Build
import android.os.Handler
import android.os.Looper
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import java.util.concurrent.CountDownLatch
import java.util.concurrent.Executors
import java.util.concurrent.TimeUnit

/**
 * Raw USB host access for the wired iPhone import.
 *
 * An iPhone plugged into an Android phone enumerates as a Still Image (PTP)
 * device. This bridge only moves bytes: the PTP conversation itself lives in
 * Dart so it can be unit tested.
 */
class PtpUsbBridge(private val context: Context) : MethodChannel.MethodCallHandler {
    private val usbManager: UsbManager =
        context.getSystemService(Context.USB_SERVICE) as UsbManager
    private val main = Handler(Looper.getMainLooper())
    private val worker = Executors.newSingleThreadExecutor()

    private var connection: UsbDeviceConnection? = null
    private var usbInterface: UsbInterface? = null
    private var endpointIn: UsbEndpoint? = null
    private var endpointOut: UsbEndpoint? = null
    private var tls: TlsPipe? = null
    private var permissionLatch: CountDownLatch? = null
    private var permissionGranted = false

    private val permissionReceiver = object : BroadcastReceiver() {
        override fun onReceive(ctx: Context?, intent: Intent?) {
            if (intent?.action != ACTION_PERMISSION) return
            permissionGranted = intent.getBooleanExtra(UsbManager.EXTRA_PERMISSION_GRANTED, false)
            permissionLatch?.countDown()
        }
    }

    override fun onMethodCall(call: MethodCall, result: MethodChannel.Result) {
        when (call.method) {
            "devices" -> result.success(devices())
            "requestPermission" -> requestPermission(call.argument<Int>("id"), result)
            "open" -> open(call.argument<Int>("id"), call.argument<String>("mode"), result)
            "write" -> write(call.argument<ByteArray>("data"), result)
            "read" -> read(
                call.argument<Int>("length") ?: 0,
                call.argument<Int>("timeout") ?: 2000,
                result,
            )
            "tlsStart" -> tlsStart(result)
            "tlsStop" -> {
                tls?.close()
                tls = null
                result.success(null)
            }
            "close" -> {
                close()
                result.success(null)
            }
            else -> result.notImplemented()
        }
    }

    private fun devices(): List<Map<String, Any>> {
        return usbManager.deviceList.values.map { device ->
            val still = stillImageInterface(device) != null
            mapOf(
                "id" to device.deviceId,
                "name" to (device.productName ?: device.deviceName),
                "vendorId" to device.vendorId,
                "productId" to device.productId,
                "apple" to (device.vendorId == APPLE_VENDOR_ID),
                "stillImage" to still,
                "granted" to usbManager.hasPermission(device),
            )
        }
    }

    private fun requestPermission(id: Int?, result: MethodChannel.Result) {
        val device = device(id) ?: return fail(result, "no such device")
        if (usbManager.hasPermission(device)) return result.success(true)

        val latch = CountDownLatch(1)
        permissionLatch = latch
        permissionGranted = false
        val filter = IntentFilter(ACTION_PERMISSION)
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
            context.registerReceiver(permissionReceiver, filter, Context.RECEIVER_NOT_EXPORTED)
        } else {
            context.registerReceiver(permissionReceiver, filter)
        }
        val flags = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
            PendingIntent.FLAG_MUTABLE
        } else {
            0
        }
        val intent = Intent(ACTION_PERMISSION).setPackage(context.packageName)
        usbManager.requestPermission(device, PendingIntent.getBroadcast(context, 0, intent, flags))

        worker.execute {
            val granted = latch.await(60, TimeUnit.SECONDS) && permissionGranted
            try {
                context.unregisterReceiver(permissionReceiver)
            } catch (_: IllegalArgumentException) {
                // already gone
            }
            permissionLatch = null
            main.post { result.success(granted) }
        }
    }

    private fun open(id: Int?, mode: String?, result: MethodChannel.Result) {
        close()
        val device = device(id) ?: return fail(result, "no such device")
        if (!usbManager.hasPermission(device)) return fail(result, "permission denied")

        val intf = if (mode == "mux") muxInterface(device) else stillImageInterface(device)
        if (intf == null) return fail(result, "no matching USB interface")
        val conn = usbManager.openDevice(device) ?: return fail(result, "cannot open device")
        if (!conn.claimInterface(intf, true)) {
            conn.close()
            return fail(result, "cannot claim interface")
        }
        var out: UsbEndpoint? = null
        var input: UsbEndpoint? = null
        for (i in 0 until intf.endpointCount) {
            val ep = intf.getEndpoint(i)
            if (ep.direction == UsbConstants.USB_DIR_OUT && ep.type == UsbConstants.USB_ENDPOINT_XFER_BULK) {
                out = ep
            }
            if (ep.direction == UsbConstants.USB_DIR_IN && ep.type == UsbConstants.USB_ENDPOINT_XFER_BULK) {
                input = ep
            }
        }
        if (out == null || input == null) {
            conn.releaseInterface(intf)
            conn.close()
            return fail(result, "no bulk endpoints")
        }

        connection = conn
        usbInterface = intf
        endpointOut = out
        endpointIn = input
        result.success(
            mapOf(
                "name" to (device.productName ?: device.deviceName),
                "vendorId" to device.vendorId,
                "productId" to device.productId,
                "maxPacket" to input.maxPacketSize,
            ),
        )
    }

    private fun write(data: ByteArray?, result: MethodChannel.Result) {
        if (data == null) return fail(result, "no data")
        val pipe = tls
        if (pipe != null) {
            worker.execute {
                try {
                    pipe.write(data)
                    main.post { result.success(data.size) }
                } catch (error: Exception) {
                    main.post { result.error("tls", error.message ?: "TLS write failed", null) }
                }
            }
            return
        }
        val conn = connection ?: return fail(result, "not open")
        val ep = endpointOut ?: return fail(result, "not open")
        worker.execute {
            var sent = 0
            while (sent < data.size) {
                val chunk = minOf(data.size - sent, MAX_CHUNK)
                val part = data.copyOfRange(sent, sent + chunk)
                val wrote = conn.bulkTransfer(ep, part, chunk, WRITE_TIMEOUT_MS)
                if (wrote <= 0) break
                sent += wrote
            }
            val total = sent
            main.post { result.success(total) }
        }
    }

    private fun read(length: Int, timeout: Int, result: MethodChannel.Result) {
        val pipe = tls
        if (pipe != null) {
            worker.execute {
                val bytes = try {
                    pipe.read(length)
                } catch (error: Exception) {
                    main.post { result.error("tls", error.message ?: "TLS read failed", null) }
                    return@execute
                }
                main.post { result.success(bytes) }
            }
            return
        }
        val conn = connection ?: return fail(result, "not open")
        val ep = endpointIn ?: return fail(result, "not open")
        worker.execute {
            val buffer = ByteArray(length)
            var filled = 0
            while (filled < length) {
                val read = conn.bulkTransfer(
                    ep,
                    buffer,
                    length - filled,
                    if (filled == 0) timeout else READ_TAIL_TIMEOUT_MS,
                )
                if (read <= 0) break
                filled += read
            }
            val out = buffer.copyOf(filled)
            main.post { result.success(out) }
        }
    }

    private fun close() {
        tls?.close()
        tls = null
        val conn = connection ?: return
        val intf = usbInterface
        try {
            if (intf != null) conn.releaseInterface(intf)
            conn.close()
        } catch (_: Exception) {
            // the device may already be gone
        }
        connection = null
        usbInterface = null
        endpointIn = null
        endpointOut = null
    }

    private fun device(id: Int?): UsbDevice? {
        if (id == null) return null
        return usbManager.deviceList.values.firstOrNull { it.deviceId == id }
    }

    private fun muxInterface(device: UsbDevice): UsbInterface? {
        for (i in 0 until device.interfaceCount) {
            val intf = device.getInterface(i)
            if (intf.interfaceClass == 0xFF && intf.interfaceSubclass == 0xFE &&
                intf.interfaceProtocol == 0x02
            ) {
                return intf
            }
        }
        for (i in 0 until device.interfaceCount) {
            val intf = device.getInterface(i)
            if (intf.interfaceClass == 0xFF && hasBulkPair(intf)) return intf
        }
        return null
    }

    private fun hasBulkPair(intf: UsbInterface): Boolean {
        var input = false
        var output = false
        for (i in 0 until intf.endpointCount) {
            val ep = intf.getEndpoint(i)
            if (ep.type != UsbConstants.USB_ENDPOINT_XFER_BULK) continue
            if (ep.direction == UsbConstants.USB_DIR_IN) input = true
            if (ep.direction == UsbConstants.USB_DIR_OUT) output = true
        }
        return input && output
    }

    private fun tlsStart(result: MethodChannel.Result) {
        if (connection == null || endpointIn == null || endpointOut == null) {
            return fail(result, "open the device first")
        }
        worker.execute {
            try {
                val pipe = TlsPipe(context, ::rawWrite, ::rawRead)
                pipe.handshake()
                tls = pipe
                main.post { result.success(null) }
            } catch (error: Exception) {
                main.post { result.error("tls", error.message ?: "TLS failed", null) }
            }
        }
    }

    private fun rawWrite(data: ByteArray): Int {
        val conn = connection ?: return 0
        val ep = endpointOut ?: return 0
        var sent = 0
        while (sent < data.size) {
            val chunk = minOf(data.size - sent, 16 * 1024)
            val wrote = conn.bulkTransfer(ep, data, sent, chunk, 5000)
            if (wrote <= 0) break
            sent += wrote
        }
        return sent
    }

    private fun rawRead(max: Int): ByteArray {
        val conn = connection ?: return ByteArray(0)
        val ep = endpointIn ?: return ByteArray(0)
        val buffer = ByteArray(max)
        val read = conn.bulkTransfer(ep, buffer, max, 4000)
        return if (read > 0) buffer.copyOf(read) else ByteArray(0)
    }

    private fun stillImageInterface(device: UsbDevice): UsbInterface? {
        for (i in 0 until device.interfaceCount) {
            val intf = device.getInterface(i)
            if (intf.interfaceClass == UsbConstants.USB_CLASS_STILL_IMAGE) return intf
        }
        return null
    }

    private fun fail(result: MethodChannel.Result, message: String) {
        main.post { result.error("ptp", message, null) }
    }

    private companion object {
        const val ACTION_PERMISSION = "dev.ihrsmed.fileshare.USB_PERMISSION"
        const val APPLE_VENDOR_ID = 0x05AC
        const val MAX_CHUNK = 16 * 1024
        const val WRITE_TIMEOUT_MS = 5000
        const val READ_TAIL_TIMEOUT_MS = 3000
    }
}
