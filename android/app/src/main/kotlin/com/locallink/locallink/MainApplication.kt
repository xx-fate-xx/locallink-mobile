package com.locallink.locallink

import android.app.Application
import com.yandex.mapkit.MapKitFactory

class MainApplication : Application() {
    override fun onCreate() {
        super.onCreate()

        // Read Yandex key from Gradle property/environment through BuildConfig.
        val yandexApiKey = BuildConfig.YANDEX_MAPKIT_API_KEY
        if (yandexApiKey.isNotBlank()) {
            MapKitFactory.setApiKey(yandexApiKey)
        }
    }
}
