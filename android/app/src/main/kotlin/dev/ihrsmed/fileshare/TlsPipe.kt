package dev.ihrsmed.fileshare

import android.content.Context
import java.nio.ByteBuffer
import java.security.KeyFactory
import java.security.KeyStore
import java.security.cert.CertificateFactory
import java.security.cert.X509Certificate
import java.security.spec.PKCS8EncodedKeySpec
import javax.net.ssl.KeyManagerFactory
import javax.net.ssl.SSLContext
import javax.net.ssl.SSLEngine
import javax.net.ssl.SSLEngineResult
import javax.net.ssl.X509KeyManager
import javax.net.ssl.X509TrustManager

/**
 * TLS over the USB bulk pipe, used after lockdown asks for a secure session.
 *
 * The iPhone presents a self-signed certificate that it also hands back during
 * pairing, and it authenticates us by the certificate we send, so the engine
 * runs with a fixed host identity and a permissive trust manager.
 */
class TlsPipe(
    context: Context,
    private val rawWrite: (ByteArray) -> Int,
    private val rawRead: (Int) -> ByteArray,
) {
    private val engine: SSLEngine = buildContext(context).createSSLEngine().apply {
        useClientMode = true
        beginHandshake()
    }
    private val appIn: ByteBuffer = ByteBuffer.allocate(MAX_APP)
    private var pending = ByteArray(0)
    private var closed = false

    fun handshake() {
        guard("handshake") {
            val status = engine.handshakeStatus
            status == SSLEngineResult.HandshakeStatus.FINISHED ||
                status == SSLEngineResult.HandshakeStatus.NOT_HANDSHAKING
        }
    }

    fun write(data: ByteArray) {
        val source = ByteBuffer.wrap(data)
        while (source.hasRemaining()) {
            val out = ByteBuffer.allocate(engine.session.packetBufferSize.coerceAtLeast(16 * 1024))
            engine.wrap(source, out)
            flush(out)
        }
    }

    fun read(max: Int): ByteArray {
        if (appIn.position() > 0) {
            appIn.flip()
            val size = minOf(max, appIn.remaining())
            val out = ByteArray(size)
            appIn.get(out)
            appIn.compact()
            return out
        }
        var attempts = 0
        while (attempts++ < 400) {
            if (closed) return ByteArray(0)
            pump()
            if (appIn.position() > 0) {
                appIn.flip()
                val size = minOf(max, appIn.remaining())
                val out = ByteArray(size)
                appIn.get(out)
                appIn.compact()
                return out
            }
            if (engine.isInboundDone) {
                closed = true
                return ByteArray(0)
            }
            if (pending.isEmpty()) {
                val chunk = rawRead(MAX_RECORD)
                if (chunk.isEmpty()) {
                    closed = true
                    return ByteArray(0)
                }
                pending += chunk
            }
        }
        return ByteArray(0)
    }

    fun close() {
        try {
            engine.closeOutbound()
            val out = ByteBuffer.allocate(engine.session.packetBufferSize.coerceAtLeast(1024))
            engine.wrap(ByteBuffer.allocate(0), out)
            flush(out)
        } catch (_: Exception) {
            // the pipe may already be gone
        }
        closed = true
    }

    private fun guard(what: String, done: () -> Boolean) {
        var attempts = 0
        while (!done()) {
            if (closed) throw IllegalStateException("TLS $what: pipe closed")
            pump()
            if (attempts++ > 2000) throw IllegalStateException("TLS $what stuck")
        }
    }

    private fun pump() {
        when (engine.handshakeStatus) {
            SSLEngineResult.HandshakeStatus.NEED_WRAP -> {
                val out = ByteBuffer.allocate(engine.session.packetBufferSize.coerceAtLeast(16 * 1024))
                engine.wrap(ByteBuffer.allocate(0), out)
                flush(out)
            }
            SSLEngineResult.HandshakeStatus.NEED_UNWRAP -> {
                if (pending.isEmpty()) {
                    val chunk = rawRead(MAX_RECORD)
                    if (chunk.isEmpty()) {
                        closed = true
                        return
                    }
                    pending += chunk
                }
                val src = ByteBuffer.wrap(pending)
                val result = engine.unwrap(src, appIn)
                pending = pending.copyOfRange(src.position(), pending.size)
                if (result.status == SSLEngineResult.Status.BUFFER_UNDERFLOW && pending.isEmpty()) {
                    val chunk = rawRead(MAX_RECORD)
                    if (chunk.isEmpty()) closed = true else pending += chunk
                }
            }
            SSLEngineResult.HandshakeStatus.NEED_TASK -> engine.delegatedTask?.run()
            else -> Unit
        }
    }

    private fun flush(out: ByteBuffer) {
        out.flip()
        if (!out.hasRemaining()) return
        val bytes = ByteArray(out.remaining())
        out.get(bytes)
        rawWrite(bytes)
    }

    private fun buildContext(context: Context): SSLContext {
        val certificate = context.assets.open("host_cert.der").use {
            CertificateFactory.getInstance("X.509").generateCertificate(it) as X509Certificate
        }
        val keyBytes = context.assets.open("host_key.der").use { it.readBytes() }
        val key = KeyFactory.getInstance("RSA")
            .generatePrivate(PKCS8EncodedKeySpec(keyBytes))
        val store = KeyStore.getInstance("PKCS12")
        store.load(null, null)
        store.setKeyEntry("host", key, PASSWORD, arrayOf(certificate))
        val factory = KeyManagerFactory.getInstance("PKCS12")
        factory.init(store, PASSWORD)
        val keyManager = factory.keyManagers.filterIsInstance<X509KeyManager>().first()
        val context = SSLContext.getInstance("TLS")
        context.init(arrayOf(keyManager), arrayOf(TRUST_ALL), null)
        return context
    }

    private companion object {
        const val MAX_APP = 64 * 1024
        const val MAX_RECORD = 32 * 1024
        val PASSWORD = charArrayOf('f', 'i', 'l', 'e', 's', 'h', 'a', 'r', 'e')

        val TRUST_ALL = object : X509TrustManager {
            override fun checkClientTrusted(chain: Array<out X509Certificate>?, authType: String?) = Unit
            override fun checkServerTrusted(chain: Array<out X509Certificate>?, authType: String?) = Unit
            override fun getAcceptedIssuers(): Array<X509Certificate> = emptyArray()
        }
    }
}
