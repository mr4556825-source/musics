set -e
flutter create --platforms=android,windows --project-name syncwave --org app.syncwave .
rm -f test/widget_test.dart
flutter pub add just_audio:^0.10.0 just_audio_windows file_picker:^10.0.0 nsd permission_handler path_provider path crypto sqflite sqflite_common_ffi
M=android/app/src/main/AndroidManifest.xml
P=""
for x in INTERNET ACCESS_NETWORK_STATE CHANGE_WIFI_MULTICAST_STATE READ_MEDIA_AUDIO READ_EXTERNAL_STORAGE; do
  P="$P<uses-permission android:name=\"android.permission.$x\"/>"
done
sed -i "s|<application|$P<application|" $M
