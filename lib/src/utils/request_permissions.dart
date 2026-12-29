import 'package:permission_handler/permission_handler.dart';

void listenForPermissions() async {
    final status = await Permission.microphone.status;
    switch (status) {
        case PermissionStatus.denied:
        requestForPermission();
        break;
        case PermissionStatus.granted:
        break;
        case PermissionStatus.limited:
        break;
        case PermissionStatus.permanentlyDenied:
        break;
        case PermissionStatus.provisional:
        break;
        case PermissionStatus.restricted:
        break;
    }
}

Future<void> requestForPermission() async {
    await Permission.microphone.request();
}