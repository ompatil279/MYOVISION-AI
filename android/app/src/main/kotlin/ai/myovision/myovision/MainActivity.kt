package ai.myovision.myovision

import android.content.Intent
import android.app.Activity
import android.speech.tts.TextToSpeech
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    private var speech: TextToSpeech? = null
    private var export: Pair<ByteArray?, MethodChannel.Result>? = null

    @Deprecated("Flutter activity result bridge")
    override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {
        if (requestCode != 8042 && requestCode != 8043) {
            super.onActivityResult(requestCode, resultCode, data)
            return
        }
        val pending = export ?: return
        export = null
        val uri = data?.data
        if (resultCode != Activity.RESULT_OK || uri == null) {
            pending.second.success(if (requestCode == 8043) null else false)
            return
        }
        Thread {
            try {
                if (requestCode == 8043) {
                    val buffer = java.io.ByteArrayOutputStream()
                    checkNotNull(contentResolver.openInputStream(uri)).use { input ->
                        val chunk = ByteArray(32 * 1024)
                        while (true) {
                            val n = input.read(chunk)
                            if (n < 0) break
                            check(n > 0 && buffer.size() + n <= 16 * 1024 * 1024)
                            buffer.write(chunk, 0, n)
                        }
                    }
                    val bytes = buffer.toByteArray()
                    runOnUiThread { pending.second.success(bytes) }
                } else {
                    checkNotNull(contentResolver.openOutputStream(uri, "wt")).use {
                        it.write(checkNotNull(pending.first))
                    }
                    runOnUiThread { pending.second.success(true) }
                }
            } catch (e: Exception) {
                runOnUiThread { pending.second.error("io", "Could not transfer file", null) }
            }
        }.start()
    }

    private val worker = java.util.concurrent.Executors.newSingleThreadExecutor()
    private fun deviceKey(): javax.crypto.SecretKey {
        val alias = "ai.myovision.journal.v1"
        val keys = java.security.KeyStore.getInstance("AndroidKeyStore").apply { load(null) }
        val existing = keys.getKey(alias, null)
        if (existing != null) return existing as javax.crypto.SecretKey
        val generator = javax.crypto.KeyGenerator.getInstance("AES", "AndroidKeyStore")
        generator.init(android.security.keystore.KeyGenParameterSpec.Builder(alias,
            android.security.keystore.KeyProperties.PURPOSE_ENCRYPT or
                android.security.keystore.KeyProperties.PURPOSE_DECRYPT)
            .setKeySize(256).setBlockModes("GCM").setEncryptionPaddings("NoPadding").build())
        return generator.generateKey()
    }

    private fun journalChannel(engine: FlutterEngine) {
        MethodChannel(engine.dartExecutor.binaryMessenger, "myovision/vault")
            .setMethodCallHandler { call, reply ->
                if (call.method != "seal" && call.method != "open") {
                    reply.notImplemented()
                    return@setMethodCallHandler
                }
                worker.execute {
                    try {
                        val data = checkNotNull(call.argument<ByteArray>("data"))
                        val aad = checkNotNull(call.argument<String>("context"))
                        val cipher = javax.crypto.Cipher.getInstance("AES/GCM/NoPadding")
                        val encrypt = call.method == "seal"
                        if (encrypt) {
                            cipher.init(javax.crypto.Cipher.ENCRYPT_MODE, deviceKey())
                        } else {
                            require(data.size >= 28)
                            cipher.init(javax.crypto.Cipher.DECRYPT_MODE, deviceKey(),
                                javax.crypto.spec.GCMParameterSpec(128, data, 0, 12))
                        }
                        cipher.updateAAD(aad.toByteArray(Charsets.UTF_8))
                        val output = if (encrypt) {
                            require(cipher.iv.size == 12)
                            cipher.iv + cipher.doFinal(data)
                        } else cipher.doFinal(data, 12, data.size - 12)
                        runOnUiThread { reply.success(output) }
                    } catch (_: Exception) {
                        runOnUiThread { reply.error("vault", "Journal protection unavailable", null) }
                    }
                }
            }
    }

    private var ready = false

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        journalChannel(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "myovision/device")
            .setMethodCallHandler { call, reply ->
                if (call.method != "sample") {
                    reply.notImplemented()
                    return@setMethodCallHandler
                }
                val battery = registerReceiver(null, android.content.IntentFilter(Intent.ACTION_BATTERY_CHANGED))
                val level = battery?.getIntExtra(android.os.BatteryManager.EXTRA_LEVEL, -1) ?: -1
                val scale = battery?.getIntExtra(android.os.BatteryManager.EXTRA_SCALE, -1) ?: -1
                val plug = battery?.getIntExtra(android.os.BatteryManager.EXTRA_PLUGGED, -1) ?: -1
                val thermal = if (android.os.Build.VERSION.SDK_INT >= 29) {
                    val manager = getSystemService(android.os.PowerManager::class.java)
                    manager?.currentThermalStatus
                } else null
                reply.success(mapOf(
                    "level" to if (scale > 0 && level in 0..scale) (100.0 * level / scale + 0.5).toInt() else null,
                    "unplugged" to (plug == 0),
                    "thermal" to thermal,
                    "os" to "Android"
                ))
            }
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "myovision/reports")
            .setMethodCallHandler { call, result ->
                if (call.method !in listOf("saveCsv", "savePdf", "saveVault", "openVault")) {
                    result.notImplemented()
                } else if (export != null) {
                    result.error("busy", "Picker already active", null)
                } else {
                    val reading = call.method == "openVault"
                    val bytes = when (call.method) {
                        "openVault" -> null
                        "saveCsv" -> (call.arguments as String).toByteArray(Charsets.UTF_8)
                        else -> call.arguments as ByteArray
                    }
                    export = Pair(bytes, result)
                    try {
                        val intent = Intent(if (reading) Intent.ACTION_OPEN_DOCUMENT else Intent.ACTION_CREATE_DOCUMENT).apply {
                            addCategory(Intent.CATEGORY_OPENABLE)
                            type = when (call.method) {
                                "openVault" -> "*/*"
                                "savePdf" -> "application/pdf"
                                "saveCsv" -> "text/csv"
                                else -> "application/octet-stream"
                            }
                            if (!reading) {
                                val name = when (call.method) {
                                    "savePdf" -> "MYOVISION-workout.pdf"
                                    "saveCsv" -> "MYOVISION-workout.csv"
                                    else -> "MYOVISION-sets.bin"
                                }
                                putExtra(Intent.EXTRA_TITLE, name)
                            }
                        }
                        startActivityForResult(intent, if (reading) 8043 else 8042)
                    } catch (e: Exception) {
                        export = null
                        result.error("picker", "No file picker", null)
                    }
                }
            }
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "myovision/coach")
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "prepare" -> {
                        if (speech != null) {
                            result.success(ready)
                        } else {
                            speech = TextToSpeech(applicationContext) { status ->
                                val engine = speech
                                val local = engine?.voices?.firstOrNull {
                                    it.locale.language == "en" && !it.isNetworkConnectionRequired &&
                                        "notInstalled" !in it.features.orEmpty()
                                }
                                ready = status == TextToSpeech.SUCCESS && engine != null &&
                                    local != null && engine.setVoice(local) == TextToSpeech.SUCCESS
                                result.success(ready)
                            }
                        }
                    }
                    "stop" -> { speech?.stop(); result.success(true) }
                    "sayHi", "sayMr" -> {
                        val engine = speech
                        val lang = if (call.method == "sayHi") "hi" else "mr"
                        val candidate = engine?.voices?.firstOrNull {
                            it.locale.language == lang && !it.isNetworkConnectionRequired &&
                                "notInstalled" !in it.features.orEmpty()
                        }
                        val previous = engine?.voice
                        if (!ready || engine == null || candidate == null || previous == null) {
                            result.success(false)
                        } else {
                            val spoken = try {
                                engine.setVoice(candidate) == TextToSpeech.SUCCESS &&
                                    engine.speak(call.arguments as String, TextToSpeech.QUEUE_FLUSH, null, "correction") == TextToSpeech.SUCCESS
                            } finally {
                                engine.setVoice(previous)
                            }
                            result.success(spoken)
                        }
                    }
                    "say" -> result.success(ready && speech?.speak(
                        call.arguments as String, TextToSpeech.QUEUE_FLUSH, null, "cue"
                    ) == TextToSpeech.SUCCESS)
                    else -> result.notImplemented()
                }
            }
    }

    override fun onPause() {
        speech?.stop()
        super.onPause()
    }

    override fun onDestroy() {
        worker.shutdown()
        speech?.shutdown()
        speech = null
        ready = false
        super.onDestroy()
    }
}
