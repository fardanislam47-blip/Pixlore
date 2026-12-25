# Keep AndroidBridge JavascriptInterface methods
-keepclassmembers class com.pixlore.app.MainActivity$AndroidBridge {
    @android.webkit.JavascriptInterface <methods>;
}
