import 'dart:io';

import 'package:dash_chat_2/dash_chat_2.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_gemini/flutter_gemini.dart';
import 'package:image_picker/image_picker.dart';

class HomePage extends StatefulWidget {
  const HomePage({super.key});

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  final ImagePicker picker = ImagePicker();
  final Gemini gemini = Gemini.instance;

  List<ChatMessage> messages = [];

  final ChatUser currentUser = ChatUser(id: "0", firstName: "User");

  final ChatUser geminiUser = ChatUser(
    id: "1",
    firstName: "Gemini",
    profileImage:
        "https://pnghdpro.com/wp-content/themes/pnghdpro/download/social-media-and-brands/gemini-app-icon.png",
  );

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        centerTitle: true,
        title: const Text(
          'Gemini Chat',
          style: TextStyle(
            color: Colors.green,
            backgroundColor: Color.fromARGB(15, 6, 129, 127),
          ),
        ),
        actions: [
          IconButton(
            onPressed: _clearChat,
            icon: const Icon(Icons.refresh, color: Colors.blueAccent),
            tooltip: 'Clear Chat',
          ),
        ],
      ),
      body: DashChat(
        inputOptions: InputOptions(
          trailing: [
            IconButton(
              icon: const Icon(Icons.photo),
              onPressed: () => _pickImage(ImageSource.gallery),
            ),
            IconButton(
              icon: const Icon(Icons.camera_alt),
              onPressed: () => _pickImage(ImageSource.camera),
            ),
          ],
        ),
        currentUser: currentUser,
        onSend: _sendMessage,
        messages: messages,
      ),
    );
  }

  void _sendMessage(ChatMessage chatMessage) async {
    setState(() {
      messages.insert(0, chatMessage);
    });

    try {
      final String question = chatMessage.text;

      // Build message parts: include image if available
      List<Part> parts = [Part.text(question)];

      if (chatMessage.medias?.isNotEmpty ?? false) {
        final file = File(chatMessage.medias!.first.url);
        final Uint8List bytes = await file.readAsBytes();

        // Correct: use Part.bytes to attach binary image data
        parts.add(Part.bytes(bytes));
        // (Alternative: parts.add(Part.uint8List(bytes)); )
      }

      // Stream Gemini response
      gemini.promptStream(parts: parts).listen((event) {
        final responseChunk =
            event?.content?.parts
                ?.map((part) {
                  if (part is TextPart) {
                    return part.text ?? '';
                  } else {
                    return '';
                  }
                })
                .join(' ')
                .trim() ??
            '';

        if (responseChunk.isEmpty) return;

        final bool lastIsGemini =
            messages.isNotEmpty && messages.first.user.id == geminiUser.id;

        if (lastIsGemini) {
          final ChatMessage last = messages.removeAt(0);
          final updated = ChatMessage(
            user: last.user,
            createdAt: last.createdAt,
            // keep space between streamed chunks to avoid word-join issues
            text: '${last.text} ${responseChunk}'
                .replaceAll(RegExp(r'\s+'), ' ')
                .trim(),
          );

          setState(() {
            messages.insert(0, updated);
          });
        } else {
          final ChatMessage geminiMessage = ChatMessage(
            user: geminiUser,
            createdAt: DateTime.now(),
            text: responseChunk,
          );

          setState(() {
            messages.insert(0, geminiMessage);
          });
        }
      });
    } catch (e) {
      debugPrint('Error: $e');
    }
  }

  // void sendMediaMessage() async {
  //   ImagePicker picker = ImagePicker();
  //   XFile? file = await picker.pickImage(source: ImageSource.gallery); // or
  //   if (file != null) {
  //     ChatMessage chatMessage = ChatMessage(
  //       user: currentUser,
  //       createdAt: DateTime.now(),
  //       text: "Describe this Picture?",
  //       medias: [
  //         ChatMedia(url: file.path, fileName: "", type: MediaType.image),
  //       ],
  //     );
  //     _sendMessage(chatMessage);
  //   }
  // }

  Future<void> _pickImage(ImageSource source) async {
    try {
      final XFile? pickedFile = await picker.pickImage(source: source);
      if (pickedFile == null) return;

      // Create a chat message with the image
      final chatMessage = ChatMessage(
        user: currentUser,
        createdAt: DateTime.now(),
        text: "Describe this Picture 👆",
        medias: [
          ChatMedia(
            url: pickedFile.path,
            fileName: pickedFile.name,
            type: MediaType.image,
          ),
        ],
      );

      // Send it to Gemini
      _sendMessage(chatMessage);
    } catch (e) {
      debugPrint("Error picking image: $e");
    }
  }

  void _clearChat() {
    setState(() {
      messages.clear();
    });
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text("Chat cleared. Starting a new conversation."),
        duration: Duration(seconds: 2),
      ),
    );
  }
}
