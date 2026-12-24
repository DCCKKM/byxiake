package com.byxiake.clone

import android.content.Intent

import com.byxiake.clone.bridge.BridgeChannel
import com.byxiake.clone.bridge.WebViewFactory

import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {

    private var bridge: BridgeChannel? = null

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)

        val messenger = flutterEngine.dartExecutor.binaryMessenger

        val handler = BridgeChannel(this)
        bridge = handler
        MethodChannel(messenger, "com.byxiake.clone/bridge").setMethodCallHandler(handler)

        // 内嵌 WebView（官网展示）
        flutterEngine.platformViewsController.registry
            .registerViewFactory("byxiake/webview", WebViewFactory(messenger))
    }

    override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {
        super.onActivityResult(requestCode, resultCode, data)
        bridge?.onActivityResult(requestCode, resultCode, data)
    }
}
