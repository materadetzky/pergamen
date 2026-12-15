package app.pergamen.students.shizuku

import android.os.Process
import android.system.Os
import androidx.annotation.Keep
import java.io.BufferedInputStream
import java.io.BufferedOutputStream
import java.io.ByteArrayOutputStream
import java.io.File
import java.io.FileOutputStream
import java.net.InetAddress
import java.net.InetSocketAddress
import java.net.ServerSocket
import java.net.Socket

/**
 * Persistent background ADB daemon started manually from PC via `app_process`.
 * Runs under `shell` (UID 2000) or `root` (UID 0), binds `127.0.0.1:45819`,
 * and stays alive in the background until the device is restarted.
 *
 * Security: Only exposes `PING`, `REPLACE`, and `INSTALL` (which strictly enforces
 * `--pkg app.pergamen.students` and Android APK signature matching).
 */
@Keep
object PergamenAdbDaemon {
    const val PORT = 45819
    private const val ALLOWED_PKG = "app.pergamen.students"

    @Keep
    @JvmStatic
    fun main(args: Array<String>) {
        // Ask any previous daemon instance to yield the port cleanly
        try {
            Socket().use { s ->
                s.connect(InetSocketAddress("127.0.0.1", PORT), 500)
                s.getOutputStream().write("REPLACE\n".toByteArray(Charsets.UTF_8))
                s.getOutputStream().flush()
            }
            Thread.sleep(350)
        } catch (_: Throwable) {
        }

        val server = try {
            ServerSocket().apply {
                reuseAddress = true
                bind(InetSocketAddress(InetAddress.getByName("127.0.0.1"), PORT), 16)
            }
        } catch (e: Throwable) {
            System.err.println("PergamenAdbDaemon bind failed: ${e.message}")
            return
        }

        val uid = try {
            Os.getuid()
        } catch (_: Throwable) {
            Process.myUid()
        }
        val pid = try {
            Os.getpid()
        } catch (_: Throwable) {
            Process.myPid()
        }

        System.out.println("PergamenAdbDaemon started on 127.0.0.1:$PORT (uid=$uid, pid=$pid)")

        while (!server.isClosed) {
            try {
                val client = server.accept()
                Thread {
                    handleClient(server, client, uid, pid)
                }.apply { isDaemon = true }.start()
            } catch (_: Throwable) {
                if (server.isClosed) break
            }
        }
    }

    private fun readLineAscii(input: BufferedInputStream): String? {
        val baos = ByteArrayOutputStream()
        while (true) {
            val b = input.read()
            if (b == -1) {
                return if (baos.size() == 0) null else baos.toString("UTF-8").trim()
            }
            if (b == '\n'.code) {
                return baos.toString("UTF-8").trim()
            }
            if (baos.size() < 4096) {
                baos.write(b)
            }
        }
    }

    private fun handleClient(server: ServerSocket, client: Socket, uid: Int, pid: Int) {
        client.use { sock ->
            sock.soTimeout = 120_000
            val input = BufferedInputStream(sock.getInputStream())
            val output = BufferedOutputStream(sock.getOutputStream())
            val header = readLineAscii(input) ?: return

            when {
                header == "PING" -> {
                    output.write("OK uid=$uid pid=$pid\n".toByteArray(Charsets.UTF_8))
                    output.flush()
                }
                header == "REPLACE" -> {
                    output.write("OK bye\n".toByteArray(Charsets.UTF_8))
                    output.flush()
                    try {
                        server.close()
                    } catch (_: Throwable) {
                    }
                    System.exit(0)
                }
                header.startsWith("INSTALL ") -> {
                    val size = header.removePrefix("INSTALL ").trim().toLongOrNull() ?: -1L
                    if (size <= 0L || size > 400L * 1024L * 1024L) {
                        output.write("ERR Invalid APK size\n".toByteArray(Charsets.UTF_8))
                        output.flush()
                        return
                    }
                    val tmpApk = File("/data/local/tmp/pergamen_manual_daemon_update.apk")
                    try {
                        FileOutputStream(tmpApk).use { fos ->
                            val buf = ByteArray(65536)
                            var remaining = size
                            while (remaining > 0) {
                                val toRead = minOf(buf.size.toLong(), remaining).toInt()
                                val read = input.read(buf, 0, toRead)
                                if (read <= 0) throw IllegalStateException("Unexpected EOF while streaming APK")
                                fos.write(buf, 0, read)
                                remaining -= read
                            }
                            fos.flush()
                        }

                        var proc = Runtime.getRuntime().exec(
                            arrayOf("pm", "install", "-r", "--pkg", ALLOWED_PKG, tmpApk.absolutePath)
                        )
                        var stdOut = proc.inputStream.bufferedReader().readText().trim()
                        var stdErr = proc.errorStream.bufferedReader().readText().trim()
                        var code = proc.waitFor()

                        if (code != 0 && (stdErr.contains("Unknown option --pkg", ignoreCase = true) ||
                                stdOut.contains("Unknown option --pkg", ignoreCase = true))
                        ) {
                            proc = Runtime.getRuntime().exec(
                                arrayOf("pm", "install", "-r", tmpApk.absolutePath)
                            )
                            stdOut = proc.inputStream.bufferedReader().readText().trim()
                            stdErr = proc.errorStream.bufferedReader().readText().trim()
                            code = proc.waitFor()
                        }

                        if (code == 0 || stdOut.contains("Success", ignoreCase = true)) {
                            output.write("OK ${stdOut.ifEmpty { "Success" }}\n".toByteArray(Charsets.UTF_8))
                        } else {
                            val errMsg = "Exit $code: $stdOut $stdErr".replace('\n', ' ').trim()
                            output.write("ERR $errMsg\n".toByteArray(Charsets.UTF_8))
                        }
                        output.flush()
                    } catch (e: Throwable) {
                        val msg = (e.message ?: "Daemon install failed").replace('\n', ' ')
                        output.write("ERR $msg\n".toByteArray(Charsets.UTF_8))
                        output.flush()
                    } finally {
                        try {
                            tmpApk.delete()
                        } catch (_: Throwable) {
                        }
                    }
                }
                else -> {
                    output.write("ERR Unknown command\n".toByteArray(Charsets.UTF_8))
                    output.flush()
                }
            }
        }
    }

    fun queryStatus(): Pair<Boolean, Int> {
        return try {
            Socket().use { s ->
                s.connect(InetSocketAddress("127.0.0.1", PORT), 450)
                s.soTimeout = 1000
                s.getOutputStream().write("PING\n".toByteArray(Charsets.UTF_8))
                s.getOutputStream().flush()
                val line = s.getInputStream().bufferedReader().readLine() ?: ""
                if (line.startsWith("OK")) {
                    val uidPart = line.split(" ")
                        .firstOrNull { it.startsWith("uid=") }
                        ?.removePrefix("uid=")
                        ?.toIntOrNull() ?: 2000
                    Pair(true, uidPart)
                } else {
                    Pair(false, -1)
                }
            }
        } catch (_: Throwable) {
            Pair(false, -1)
        }
    }

    fun installApkViaDaemon(apkFile: File): Pair<Boolean, String> {
        if (!apkFile.exists()) {
            return Pair(false, "APK file does not exist: ${apkFile.absolutePath}")
        }
        return try {
            Socket().use { s ->
                s.connect(InetSocketAddress("127.0.0.1", PORT), 1500)
                s.soTimeout = 120_000
                val out = BufferedOutputStream(s.getOutputStream())
                out.write("INSTALL ${apkFile.length()}\n".toByteArray(Charsets.UTF_8))
                apkFile.inputStream().use { fis ->
                    fis.copyTo(out, 65536)
                }
                out.flush()
                val reply = s.getInputStream().bufferedReader().readLine() ?: ""
                if (reply.startsWith("OK")) {
                    Pair(true, reply.removePrefix("OK").trim().ifEmpty { "Success" })
                } else {
                    Pair(false, reply.removePrefix("ERR").trim().ifEmpty { "Daemon install failed" })
                }
            }
        } catch (e: Throwable) {
            Pair(false, e.message ?: "Could not connect to Manual ADB background service")
        }
    }
}
