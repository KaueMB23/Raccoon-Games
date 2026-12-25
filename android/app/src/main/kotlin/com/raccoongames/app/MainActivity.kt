package com.raccoongames.app

import android.content.ActivityNotFoundException
import android.content.Intent
import androidx.core.content.FileProvider
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.io.File

class MainActivity : FlutterActivity() {
    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "$packageName/atualizacao")
            .setMethodCallHandler { pedido, resposta ->
                if (pedido.method != "instalar") {
                    resposta.notImplemented()
                    return@setMethodCallHandler
                }
                try {
                    abrirInstalacao(File(pedido.arguments as String))
                    resposta.success(null)
                } catch (erro: ActivityNotFoundException) {
                    resposta.error("SEM_INSTALADOR", erro.message, null)
                }
            }
    }

    /** O Android pergunta à pessoa, confere a assinatura e troca o app. */
    private fun abrirInstalacao(apk: File) {
        val endereco = FileProvider.getUriForFile(this, "$packageName.atualizacao", apk)
        startActivity(
            Intent(Intent.ACTION_VIEW)
                .setDataAndType(endereco, "application/vnd.android.package-archive")
                // Em uma tarefa própria, a instalação continua quando o Android fecha o
                // app para trocá-lo.
                .addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION or Intent.FLAG_ACTIVITY_NEW_TASK),
        )
    }
}
