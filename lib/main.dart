import 'dart:io';
import 'package:flutter/material.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:image_picker/image_picker.dart';
import 'package:video_player/video_player.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Firebase.initializeApp();
  runApp(const FamilyAlbumApp());
}

class FamilyAlbumApp extends StatelessWidget {
  const FamilyAlbumApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'Family Album',
      theme: ThemeData(primarySwatch: Colors.indigo),
      home: const AlbumHomePage(),
    );
  }
}

class AlbumHomePage extends StatefulWidget {
  const AlbumHomePage({super.key});

  @override
  State<AlbumHomePage> createState() => _AlbumHomePageState();
}

class _AlbumHomePageState extends State<AlbumHomePage> {
  final ImagePicker _picker = ImagePicker();

  Future<void> _uploadMedia({required bool isVideo}) async {
    if (isVideo) {
      final XFile? videoPicked = await _picker.pickVideo(source: ImageSource.gallery);
      if (videoPicked == null) return;
      await _saveToFirestore(File(videoPicked.path), true);
    } else {
      final XFile? filePicked = await _picker.pickImage(source: ImageSource.gallery);
      if (filePicked == null) return;
      await _saveToFirestore(File(filePicked.path), false);
    }
  }

  Future<void> _saveToFirestore(File file, bool isVideo) async {
    await FirebaseFirestore.instance.collection("uploads").add({
      "localPath": file.path, // ✅ store only local path
      "type": isVideo ? "video" : "image",
      "timestamp": FieldValue.serverTimestamp(),
    });
  }

  void _showUploadOptions() {
    showModalBottomSheet(
      context: context,
      builder: (_) => SafeArea(
        child: Wrap(
          children: [
            ListTile(
              leading: const Icon(Icons.photo),
              title: const Text("Upload Photo"),
              onTap: () {
                Navigator.pop(context);
                _uploadMedia(isVideo: false);
              },
            ),
            ListTile(
              leading: const Icon(Icons.videocam),
              title: const Text("Upload Video"),
              onTap: () {
                Navigator.pop(context);
                _uploadMedia(isVideo: true);
              },
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text("Family Album"), centerTitle: true),
      body: StreamBuilder<QuerySnapshot>(
        stream: FirebaseFirestore.instance
            .collection("uploads")
            .orderBy("timestamp", descending: true)
            .snapshots(),
        builder: (context, snapshot) {
          if (!snapshot.hasData) {
            return const Center(child: CircularProgressIndicator());
          }

          final docs = snapshot.data!.docs;

          return GridView.builder(
            padding: const EdgeInsets.all(10),
            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: 2, crossAxisSpacing: 10, mainAxisSpacing: 10),
            itemCount: docs.length,
            itemBuilder: (context, index) {
              final data = docs[index].data() as Map<String, dynamic>;
              if (data["type"] == "image") {
                return ClipRRect(
                  borderRadius: BorderRadius.circular(15),
                  child: Image.file(File(data["localPath"]), fit: BoxFit.cover),
                );
              } else {
                return VideoThumbnail(path: data["localPath"]);
              }
            },
          );
        },
      ),
      floatingActionButton: FloatingActionButton(
        onPressed: _showUploadOptions,
        child: const Icon(Icons.add),
      ),
    );
  }
}

class VideoThumbnail extends StatefulWidget {
  final String path;
  const VideoThumbnail({super.key, required this.path});

  @override
  State<VideoThumbnail> createState() => _VideoThumbnailState();
}

class _VideoThumbnailState extends State<VideoThumbnail> {
  late VideoPlayerController _controller;
  bool _initialized = false;

  @override
  void initState() {
    super.initState();
    _controller = VideoPlayerController.file(File(widget.path))
      ..initialize().then((_) {
        setState(() {
          _initialized = true;
        });
      });
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _openVideoPlayer() {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => FullScreenVideoPlayer(path: widget.path),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: _openVideoPlayer,
      child: Stack(
        alignment: Alignment.center,
        children: [
          _initialized
              ? AspectRatio(
                  aspectRatio: _controller.value.aspectRatio,
                  child: VideoPlayer(_controller),
                )
              : Container(color: Colors.black12),
          const Icon(Icons.play_circle_fill, color: Colors.white, size: 50),
        ],
      ),
    );
  }
}

class FullScreenVideoPlayer extends StatefulWidget {
  final String path;
  const FullScreenVideoPlayer({super.key, required this.path});

  @override
  State<FullScreenVideoPlayer> createState() => _FullScreenVideoPlayerState();
}

class _FullScreenVideoPlayerState extends State<FullScreenVideoPlayer> {
  late VideoPlayerController _controller;
  bool _isPlaying = false;

  @override
  void initState() {
    super.initState();
    _controller = VideoPlayerController.file(File(widget.path))
      ..initialize().then((_) {
        setState(() {});
        _controller.play();
        _isPlaying = true;
      });
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _togglePlayPause() {
    setState(() {
      if (_controller.value.isPlaying) {
        _controller.pause();
        _isPlaying = false;
      } else {
        _controller.play();
        _isPlaying = true;
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text("Video Player")),
      body: Center(
        child: _controller.value.isInitialized
            ? GestureDetector(
                onTap: _togglePlayPause,
                child: AspectRatio(
                  aspectRatio: _controller.value.aspectRatio,
                  child: VideoPlayer(_controller),
                ),
              )
            : const CircularProgressIndicator(),
      ),
    );
  }
}
