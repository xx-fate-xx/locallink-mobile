// android/app/src/main/kotlin/com/yourcompany/locallink/MainActivity.kt

package com.locallink.locallink

import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import com.yandex.mapkit.MapKitFactory

class MainActivity: FlutterActivity() {
    
    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
    }
    
    override fun onStart() {
        super.onStart()
        MapKitFactory.getInstance().onStart()
    }
    
    override fun onStop() {
        MapKitFactory.getInstance().onStop()
        super.onStop()
    }
}