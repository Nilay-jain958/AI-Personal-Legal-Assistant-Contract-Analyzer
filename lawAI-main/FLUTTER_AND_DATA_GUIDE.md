# LawAI: Indian Law Data Ingestion & Flutter Mobile App Guide

This guide is divided into two comprehensive sections:
1. **Part 1: Sourcing & Ingesting Complete Indian Law Data**
2. **Part 2: Step-by-Step Guide to Building the Flutter Mobile App**

---

# Part 1: Sourcing & Ingesting Indian Law Data

## 1. Why You Must Ingest More Law Data
Currently, the database only contains **6 sections** from `bns_sample.txt` (Sections 1, 2, 3, 302, 303, 304). 
If a user asks about:
- Theft, cybercrime, contracts, tenancy, consumer rights, or motor vehicles,
the similarity score will fall below the threshold and the AI cannot cite specific sections.

To make this a real-world client app, you need to populate Supabase with verified **Bare Acts**.

---

## 2. Recommended Indian Law Datasets to Ingest First

Prioritize the most common laws citizens ask about:

| Priority | Law / Act Name | Why It's Needed | Official Source |
|---|---|---|---|
| **P0** | **Bharatiya Nyaya Sanhita (BNS), 2023** | Replaced the IPC (all criminal offenses, murder, theft, assault) | [indiacode.nic.in](https://www.indiacode.nic.in) |
| **P0** | **Bharatiya Nagarik Suraksha Sanhita (BNSS), 2023** | Replaced CrPC (police arrest powers, bail, FIR procedure) | [indiacode.nic.in](https://www.indiacode.nic.in) |
| **P1** | **Bharatiya Sakshya Adhiniyam (BSA), 2023** | Replaced Indian Evidence Act (evidence, digital records) | [indiacode.nic.in](https://www.indiacode.nic.in) |
| **P1** | **Constitution of India (Fundamental Rights)** | Articles 12–35, 226, 32 (emergency rights, police misconduct) | [legislative.gov.in](https://legislative.gov.in/constitution-of-india/) |
| **P2** | **Indian Contract Act, 1872** | Powers the `/api/analyze-contract` feature | [indiacode.nic.in](https://www.indiacode.nic.in) |
| **P2** | **Consumer Protection Act, 2019** | Refund disputes, e-commerce, product liability | [indiacode.nic.in](https://www.indiacode.nic.in) |
| **P2** | **Motor Vehicles Act, 1988 (as amended)** | Traffic fines, accidents, licenses | [indiacode.nic.in](https://www.indiacode.nic.in) |

---

## 3. Step-by-Step Procedure to Add Laws

### Step 3.1: Download Clean Text of the Bare Act
1. Go to **[India Code (indiacode.nic.in)](https://www.indiacode.nic.in/)** — the official repository of all Indian Central & State Acts.
2. Search for the Act (e.g. *"Bharatiya Nyaya Sanhita"*).
3. Download the PDF or copy the text.

### Step 3.2: Format the Text for Chunking
Your ingestion pipeline (`ingestion/pipeline.py`) uses this regular expression to split sections:
```python
parts = re.split(r'\n(\d+)\.\s+', text)
```
This means each section in your `.txt` file must start on a **new line** with the **section number followed by a dot**, like this:

```text
1. Short title, commencement and application.— (1) This Act may be called the Bharatiya Nyaya Sanhita, 2023...

2. Definitions.— In this Sanhita, unless the context otherwise requires,— (1) "act" denotes as well a series of acts as a single act...

3. General explanations.— Throughout this Sanhita every definition of an offence...
```

### Step 3.3: Ingest via the API or Script
You have two ways to ingest:

#### Option A: Using the Admin API (Recommended)
You can directly upload your `.txt` or `.pdf` file using `curl` or Swagger UI (`http://127.0.0.1:8000/docs`):

```powershell
curl.exe -X POST "http://127.0.0.1:8000/api/ingest" `
  -F "file=@D:\path\to\Bharatiya_Nyaya_Sanhita.txt" `
  -F "act_name=Bharatiya Nyaya Sanhita, 2023"
```

#### Option B: Bulk Script Ingestion
Place your `.txt` files in an `acts/` directory and run a script to ingest them one by one. The model (`all-mpnet-base-v2`) runs locally on your machine, so:
- **Cost**: **$0.00** (completely free, runs on CPU/GPU).
- **Speed**: Approx. 3–5 seconds per 10 sections on a modern CPU.

---

# Part 2: Building the Flutter Mobile App

## 1. App Architecture Overview

```
+-----------------------------------------------------------+
|                     Flutter Mobile App                    |
|                                                           |
|  [Auth Screen]  --> [Home/Recent Chats] --> [Chat Screen] |
|                             |                             |
|                             +-----> [Contract Analysis]   |
+-----------------------------------------------------------+
        |                                       |
        | Supabase Flutter SDK                  | HTTP / SSE Stream
        v                                       v
+------------------------+             +--------------------+
|  Supabase (PostgreSQL) |             |   FastAPI Backend  |
|  - conversations table |             |  POST /legal-query |
|  - messages table      |             |  POST /api/analyze |
+------------------------+             +--------------------+
```

---

## 2. Step 1: Create the Flutter Project

```bash
flutter create lawai_mobile
cd lawai_mobile
```

---

## 3. Step 2: Add Required Flutter Packages (`pubspec.yaml`)

Edit your `pubspec.yaml` dependencies:

```yaml
dependencies:
  flutter:
    sdk: flutter

  # Supabase SDK for Auth, DB & Chat History
  supabase_flutter: ^2.8.0

  # HTTP & Server-Sent Events (SSE) Streaming
  http: ^1.2.0
  flutter_client_sse: ^1.2.0

  # State Management
  flutter_riverpod: ^2.5.1

  # Markdown rendering for legal citations and bold text
  flutter_markdown: ^0.7.1

  # File picker for Contract Analysis PDF uploads
  file_picker: ^8.0.0

  # UI & Icons
  google_fonts: ^6.2.0
  cupertino_icons: ^1.0.8
```

Run:
```bash
flutter pub get
```

---

## 4. Step 3: Configure Android & iOS Network Permissions

### Android (`android/app/src/main/AndroidManifest.xml`)
Allow internet access:
```xml
<manifest xmlns:android="http://schemas.android.com/apk/res/android">
    <uses-permission android:name="android.permission.INTERNET"/>
    <!-- For uploading contract PDFs -->
    <uses-permission android:name="android.permission.READ_EXTERNAL_STORAGE"/>
    ...
</manifest>
```

> **Testing on Android Emulator**: `127.0.0.1` refers to the emulator itself. Use **`http://10.0.2.2:8000`** to reach your PC's FastAPI server.

---

## 5. Step 4: Initialize Supabase in `main.dart`

```dart
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'screens/chat_screen.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  await Supabase.initialize(
    url: 'https://gihnadsuegnpwvkwvatd.supabase.co',
    anonKey: 'YOUR_SUPABASE_ANON_KEY',
  );

  runApp(const ProviderScope(child: LawAIApp()));
}

class LawAIApp extends StatelessWidget {
  const LawAIApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'LawAI India',
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(
          seedColor: const Color(0xFF1E3A8A), // Navy Blue
          brightness: Brightness.light,
        ),
        useMaterial3: true,
      ),
      home: const ChatScreen(),
    );
  }
}
```

---

## 6. Step 5: Handling SSE Streaming in Flutter

This service streams words directly from `/legal-query`:

```dart
import 'dart:convert';
import 'package:http/http.dart' as http;

class LegalApiService {
  // Use http://10.0.2.2:8000 for Android Emulator, or your deployed backend URL
  static const String baseUrl = 'http://10.0.2.2:8000';

  Stream<String> streamLegalQuery({
    required String question,
    required String userId,
    required String region,
    List<Map<String, String>> history = const [],
  }) async* {
    final client = http.Client();
    final request = http.Request(
      'POST',
      Uri.parse('$baseUrl/legal-query?stream=true'),
    );

    request.headers['Content-Type'] = 'application/json';
    request.body = jsonEncode({
      'user_id': userId,
      'region': region,
      'question': question,
      'history': history,
    });

    final response = await client.send(request);

    // Parse SSE lines (data: {"text": "..."})
    await for (final line in response.stream.toStringStream()) {
      for (final chunk in line.split('\n\n')) {
        if (chunk.startsWith('data: ')) {
          final jsonString = chunk.replaceFirst('data: ', '').trim();
          if (jsonString.isNotEmpty) {
            try {
              final parsed = jsonDecode(jsonString);
              if (parsed['text'] != null) {
                yield parsed['text'] as String;
              }
            } catch (_) {}
          }
        }
      }
    }
  }
}
```

---

## 7. Step 6: Chat UI with Real-Time Typing Effect

```dart
import 'package:flutter/material.dart';
import 'package:flutter_markdown/flutter_markdown.dart';
import '../services/legal_api_service.dart';

class ChatScreen extends StatefulWidget {
  const ChatScreen({super.key});

  @override
  State<ChatScreen> createState() => _ChatScreenState();
}

class _ChatScreenState extends State<ChatScreen> {
  final TextEditingController _controller = TextEditingController();
  final List<Map<String, String>> _messages = [];
  bool _isLoading = false;
  final LegalApiService _apiService = LegalApiService();

  void _sendMessage() async {
    final text = _controller.text.trim();
    if (text.isEmpty || _isLoading) return;

    _controller.clear();
    setState(() {
      _messages.add({'role': 'user', 'content': text});
      _messages.add({'role': 'ai', 'content': ''});
      _isLoading = true;
    });

    final aiIndex = _messages.length - 1;

    try {
      final stream = _apiService.streamLegalQuery(
        question: text,
        userId: 'mobile_user_1',
        region: 'India',
      );

      await for (final token in stream) {
        setState(() {
          _messages[aiIndex]['content'] = (_messages[aiIndex]['content'] ?? '') + token;
        });
      }
    } catch (e) {
      setState(() {
        _messages[aiIndex]['content'] = 'Error: Could not connect to LawAI server.';
      });
    } finally {
      setState(() {
        _isLoading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('LawAI India'),
        backgroundColor: const Color(0xFF1E3A8A),
        foregroundColor: Colors.white,
      ),
      body: Column(
        children: [
          Expanded(
            child: ListView.builder(
              padding: const EdgeInsets.all(16),
              itemCount: _messages.length,
              itemBuilder: (context, index) {
                final message = _messages[index];
                final isUser = message['role'] == 'user';
                return Align(
                  alignment: isUser ? Alignment.centerRight : Alignment.centerLeft,
                  child: Container(
                    margin: const EdgeInsets.symmetric(vertical: 6),
                    padding: const EdgeInsets.all(14),
                    constraints: BoxConstraints(
                      maxWidth: MediaQuery.of(context).size.width * 0.8,
                    ),
                    decoration: BoxDecoration(
                      color: isUser ? const Color(0xFF1E3A8A) : Colors.grey[200],
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: isUser
                        ? Text(
                            message['content'] ?? '',
                            style: const TextStyle(color: Colors.white),
                          )
                        : MarkdownBody(
                            data: message['content'] ?? '',
                            selectable: true,
                          ),
                  ),
                );
              },
            ),
          ),
          if (_isLoading)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 4),
              child: LinearProgressIndicator(),
            ),
          SafeArea(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
              child: Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _controller,
                      decoration: InputDecoration(
                        hintText: 'Ask any legal question...',
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(24),
                        ),
                        contentPadding: const EdgeInsets.symmetric(horizontal: 16),
                      ),
                      onSubmitted: (_) => _sendMessage(),
                    ),
                  ),
                  IconButton(
                    icon: const Icon(Icons.send, color: Color(0xFF1E3A8A)),
                    onPressed: _sendMessage,
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
```

---

## 8. Summary Checklist Before Going to Client

- [ ] **Ingest key Bare Acts** (BNS, BNSS, BSA, Contract Act) into Supabase.
- [ ] **Deploy FastAPI Backend** to a cloud provider (Render, Railway, Fly.io, or AWS EC2) so the Flutter app can reach it over HTTPS anywhere.
- [ ] **Configure Supabase RLS policies** for secure user conversation storage.
- [ ] **Build Flutter App**:
  - Chat screen with real-time SSE stream.
  - Contract analyzer upload screen with `file_picker`.
  - Regional onboarding selector (State/UT).
