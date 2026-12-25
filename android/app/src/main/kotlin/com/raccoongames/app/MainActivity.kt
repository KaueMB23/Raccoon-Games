package com.raccoongames.app

import android.app.PendingIntent
import android.content.ActivityNotFoundException
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.content.IntentFilter
import android.content.IntentSender
import android.content.pm.PackageInstaller
import android.os.Build
import android.util.Log
import androidx.annotation.RequiresApi
import androidx.core.content.ContextCompat
import androidx.core.content.FileProvider
import androidx.core.content.IntentCompat
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.io.File
import kotlin.concurrent.thread

class MainActivity : FlutterActivity() {
    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "$packageName/atualizacao")
            .setMethodCallHandler { pedido, resposta ->
                if (pedido.method != "instalar") {
                    resposta.notImplemented()
                    return@setMethodCallHandler
                }
                instalar(File(pedido.arguments as String), resposta)
            }
    }

    /**
     * Troca o app pela versão nova. Em todos os caminhos o Android só aceita um APK
     * assinado com a mesma chave deste.
     */
    private fun instalar(apk: File, resposta: MethodChannel.Result) {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.S) {
            abrirInstalacao(apk, resposta)
            return
        }
        thread {
            try {
                trocarSemPerguntar(apk, resposta)
            } catch (erro: Exception) {
                Log.w("Atualizacao", "Sem a troca direta", erro)
                runOnUiThread { abrirInstalacao(apk, resposta) }
            }
        }
    }

    /**
     * Do Android 12 em diante, um app pode atualizar a si mesmo sem a tela de
     * confirmação. Se der certo, o Android fecha o app para trocá-lo.
     */
    @RequiresApi(Build.VERSION_CODES.S)
    private fun trocarSemPerguntar(apk: File, resposta: MethodChannel.Result) {
        val instalador = packageManager.packageInstaller
        val parametros =
            PackageInstaller.SessionParams(PackageInstaller.SessionParams.MODE_FULL_INSTALL).apply {
                setAppPackageName(packageName)
                setSize(apk.length())
                setRequireUserAction(PackageInstaller.SessionParams.USER_ACTION_NOT_REQUIRED)
            }
        val numero = instalador.createSession(parametros)
        try {
            instalador.openSession(numero).use { sessao ->
                sessao.openWrite("raccoon-games", 0, apk.length()).use { destino ->
                    apk.inputStream().use { it.copyTo(destino) }
                    sessao.fsync(destino)
                }
                sessao.commit(aoTerminar(numero, apk, resposta))
            }
        } catch (erro: Exception) {
            instalador.abandonSession(numero)
            throw erro
        }
    }

    /** Recebe do Android o primeiro aviso sobre a troca e responde ao app. */
    @RequiresApi(Build.VERSION_CODES.S)
    private fun aoTerminar(numero: Int, apk: File, resposta: MethodChannel.Result): IntentSender {
        val acao = "$packageName.ATUALIZACAO_$numero"
        val receptor =
            object : BroadcastReceiver() {
                override fun onReceive(contexto: Context, aviso: Intent) {
                    applicationContext.unregisterReceiver(this)
                    when (aviso.getIntExtra(PackageInstaller.EXTRA_STATUS, PackageInstaller.STATUS_FAILURE)) {
                        // Alguns celulares perguntam mesmo assim.
                        PackageInstaller.STATUS_PENDING_USER_ACTION -> {
                            IntentCompat
                                .getParcelableExtra(aviso, Intent.EXTRA_INTENT, Intent::class.java)
                                ?.let { startActivity(it.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)) }
                            resposta.success(null)
                        }
                        PackageInstaller.STATUS_SUCCESS,
                        PackageInstaller.STATUS_FAILURE_ABORTED,
                        -> resposta.success(null)
                        else -> {
                            Log.w("Atualizacao", "${aviso.getStringExtra(PackageInstaller.EXTRA_STATUS_MESSAGE)}")
                            abrirInstalacao(apk, resposta)
                        }
                    }
                }
            }
        // Só o próprio app e o Android podem mandar este aviso.
        ContextCompat.registerReceiver(
            applicationContext,
            receptor,
            IntentFilter(acao),
            ContextCompat.RECEIVER_NOT_EXPORTED,
        )
        return PendingIntent
            .getBroadcast(
                this,
                numero,
                Intent(acao).setPackage(packageName),
                // O Android escreve o resultado dentro do aviso.
                PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_MUTABLE,
            ).intentSender
    }

    /** O caminho com a tela do Android, que pergunta à pessoa antes de trocar. */
    private fun abrirInstalacao(apk: File, resposta: MethodChannel.Result) {
        val endereco = FileProvider.getUriForFile(this, "$packageName.atualizacao", apk)
        try {
            startActivity(
                Intent(Intent.ACTION_VIEW)
                    .setDataAndType(endereco, "application/vnd.android.package-archive")
                    // Em uma tarefa própria, a instalação continua quando o Android fecha o
                    // app para trocá-lo.
                    .addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION or Intent.FLAG_ACTIVITY_NEW_TASK),
            )
            resposta.success(null)
        } catch (erro: ActivityNotFoundException) {
            resposta.error("SEM_INSTALADOR", erro.message, null)
        }
    }
}
