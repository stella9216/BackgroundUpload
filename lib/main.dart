import 'dart:io';

import 'package:background_downloader/background_downloader.dart';
import 'package:flutter/material.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:image_picker/image_picker.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

// global notifier instead of plain double
final ValueNotifier<double> currentProgressNotifier = ValueNotifier(0.0);
// ---------- Notifications ----------
final FlutterLocalNotificationsPlugin notificationsPlugin =
    FlutterLocalNotificationsPlugin();

int uploadNotificationId = 1001;

Future<void> initNotifications() async {
  const android = AndroidInitializationSettings('@mipmap/ic_launcher');
  const iOS = DarwinInitializationSettings();
  const settings = InitializationSettings(android: android, iOS: iOS);
  await notificationsPlugin.initialize(settings);
}

// ---------- Top-level callbacks ----------
void handleTaskStatus(TaskStatusUpdate update) async {
  debugPrint('Task ${update.task.taskId} status: ${update.status}');
  if (update.status == TaskStatus.complete) {
    await notificationsPlugin.show(
      uploadNotificationId,
      'Upload complete',
      'Your video was uploaded successfully',
      const NotificationDetails(
        android: AndroidNotificationDetails(
          'upload_channel',
          'Uploads',
          importance: Importance.high,
          priority: Priority.high,
        ),
      ),
    );
  } else if (update.status == TaskStatus.failed) {
    await notificationsPlugin.show(
      uploadNotificationId,
      'Upload failed',
      'Please try again',
      const NotificationDetails(
        android: AndroidNotificationDetails(
          'upload_channel',
          'Uploads',
          importance: Importance.high,
          priority: Priority.high,
        ),
      ),
    );
  }
}

@pragma('vm:entry-point')
void handleTaskProgress(TaskProgressUpdate progress) {
  final percent = (progress.progress * 100).toStringAsFixed(0);
  debugPrint('Upload progress: $percent%');
  // update notifier (on UI isolate)
  currentProgressNotifier.value = progress.progress;
}

@pragma('vm:entry-point')
Future<Task?> onTaskStartHandler(Task task) async {
  print('Upload started: ${task.taskId}');
  return task;
}

@pragma('vm:entry-point')
Future<void> onTaskFinishedHandler(TaskStatusUpdate update) async {
  print('Upload finished: ${update.status}');
}

// ---------- Main ----------
Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // Initialize notifications
  const android = AndroidInitializationSettings('@mipmap/ic_launcher');
  const iOS = DarwinInitializationSettings();
  const settings = InitializationSettings(android: android, iOS: iOS);
  await notificationsPlugin.initialize(settings);

  // iOS 10+ request permission
  if (Platform.isIOS) {
    await notificationsPlugin
        .resolvePlatformSpecificImplementation<
            IOSFlutterLocalNotificationsPlugin>()
        ?.requestPermissions(
          alert: true,
          badge: true,
          sound: true,
        );
  }

  // Register background_downloader callbacks
  FileDownloader().registerCallbacks(
    taskStatusCallback: handleTaskStatus,
    taskProgressCallback: (progress) {
      handleTaskProgress(progress);
    },
  );

  runApp(const MyApp());
}

// ---------- App ----------
class MyApp extends StatelessWidget {
  const MyApp({super.key});
  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: ThemeData(useMaterial3: true, colorSchemeSeed: Colors.indigo),
      home: const UploadScreen(),
    );
  }
}

// ---------- UploadScreen ----------
class UploadScreen extends StatefulWidget {
  const UploadScreen({super.key});
  @override
  State<UploadScreen> createState() => _UploadScreenState();
}

class _UploadScreenState extends State<UploadScreen> {
  File? videoFile;
  // double currentProgress = 0.0;
  final picker = ImagePicker();

  @override
  void dispose() {
    FileDownloader().unregisterCallbacks();
    super.dispose();
  }

  Future<void> _pickVideoFromGallery() async {
    final pickedFile = await picker.pickVideo(source: ImageSource.gallery);
    if (pickedFile == null) return;

    final tempDir = await getTemporaryDirectory();
    final fileName = p.basename(pickedFile.path);
    final copiedFile =
        await File(pickedFile.path).copy('${tempDir.path}/$fileName');

    setState(() {
      videoFile = copiedFile;
      // currentProgress = 0.0;
    });

    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Video ready for upload')),
      );
    }
  }

  Future<void> _uploadVideo() async {
    if (videoFile == null) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Pick a video first')),
        );
      }
      return;
    }
    final taskOptions = TaskOptions(
      onTaskStart: onTaskStartHandler,
      onTaskFinished: onTaskFinishedHandler,
    );
    final task = UploadTask(
      url: 'https://httpbin.org/post', // replace with your API
      filename: p.basename(videoFile!.path),
      fileField: 'file',
      fields: {'userId': '123'},
      updates: Updates.statusAndProgress,
      baseDirectory: BaseDirectory.temporary,
      options: taskOptions,
    );

    await FileDownloader().enqueue(task);
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Upload started in background')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<double>(
      valueListenable: currentProgressNotifier,
      builder: (context, value, _) {
        final percentLabel = (value * 100).toStringAsFixed(0);
        return Scaffold(
          appBar: AppBar(title: const Text('Background Upload Demo')),
          body: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 360),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  ElevatedButton.icon(
                    onPressed: _pickVideoFromGallery,
                    icon: const Icon(Icons.video_library),
                    label: const Text('Pick video from gallery'),
                  ),
                  const SizedBox(height: 12),
                  ElevatedButton.icon(
                    onPressed: _uploadVideo,
                    icon: const Icon(Icons.cloud_upload),
                    label: const Text('Upload in background'),
                  ),
                  const SizedBox(height: 24),
                  LinearProgressIndicator(value: value),
                  const SizedBox(height: 8),
                  Text('Progress: $percentLabel%'),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}
