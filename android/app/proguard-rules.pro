# Aturan R8/ProGuard untuk dependency Midtrans SDK.
# Midtrans SDK mereferensikan kelas internal Gson yang tidak ada di versi
# Gson yang dipakai aplikasi, sehingga R8 gagal saat build release.
-dontwarn com.google.gson.**
-dontwarn com.google.gson.internal.bind.DateTypeAdapter
-keep class com.google.gson.** { *; }
-keep class com.midtrans.** { *; }
