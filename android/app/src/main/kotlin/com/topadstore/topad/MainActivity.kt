package com.topadstore.topad

import android.app.NotificationChannel
import android.app.NotificationManager
import android.os.Build
import android.os.Bundle
import io.flutter.embedding.android.FlutterFragmentActivity

// FlutterFragmentActivity: مطلوب لنافذة البصمة (local_auth)
class MainActivity : FlutterFragmentActivity() {
    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        // قناة الإشعارات (أندرويد 8+): تظهر في إعدادات الجوال باسم «العروض والإشعارات» وتنبثق أعلى الشاشة
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            val channel = NotificationChannel("topad_default", "العروض والإشعارات", NotificationManager.IMPORTANCE_HIGH)
            channel.description = "العروض والخصومات وتحديثات طلباتك من ملك المستقبل"
            getSystemService(NotificationManager::class.java)?.createNotificationChannel(channel)
        }
    }
}
