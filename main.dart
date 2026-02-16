import 'package:flutter/material.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_database/firebase_database.dart';
import 'package:speech_to_text/speech_to_text.dart'; // Added for voice
import 'firebase_options.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform);
  runApp(const MyApp());
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: ThemeData.dark().copyWith(
        primaryColor: Colors.cyanAccent,
        scaffoldBackgroundColor: const Color(0xFF0A0E21),
      ),
      home: StreamBuilder<User?>(
        stream: FirebaseAuth.instance.authStateChanges(),
        builder: (context, snapshot) {
          if (snapshot.hasData) return const RelayDashboard();
          return const LoginPage();
        },
      ),
    );
  }
}

// --- 1. LOGIN PAGE (Unchanged) ---
class LoginPage extends StatefulWidget {
  const LoginPage({super.key});
  @override
  State<LoginPage> createState() => _LoginPageState();
}

class _LoginPageState extends State<LoginPage> {
  final _email = TextEditingController();
  final _pass = TextEditingController();

  Future<void> _login() async {
    try {
      await FirebaseAuth.instance.signInWithEmailAndPassword(
        email: _email.text.trim(),
        password: _pass.text.trim(),
      );
    } catch (e) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(e.toString())));
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Padding(
        padding: const EdgeInsets.all(25.0),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Icon(Icons.shield_moon, size: 80, color: Colors.cyanAccent),
            const SizedBox(height: 20),
            TextField(
              controller: _email,
              decoration: const InputDecoration(labelText: "Admin Email"),
            ),
            TextField(
              controller: _pass,
              obscureText: true,
              decoration: const InputDecoration(labelText: "Password"),
            ),
            const SizedBox(height: 30),
            ElevatedButton(
              onPressed: _login,
              child: const Text("ACCESS DASHBOARD"),
            ),
          ],
        ),
      ),
    );
  }
}

// --- 2. MAIN DASHBOARD (Updated for Voice) ---
class RelayDashboard extends StatefulWidget {
  const RelayDashboard({super.key});

  @override
  State<RelayDashboard> createState() => _RelayDashboardState();
}

class _RelayDashboardState extends State<RelayDashboard> {
  final SpeechToText _speechToText = SpeechToText();
  bool _isListening = false;
  String _statusText = "Tap mic to speak";

  @override
  void initState() {
    super.initState();
    _initSpeech();
  }

  void _initSpeech() async {
    await _speechToText.initialize();
    setState(() {});
  }

  void _startListening() async {
    await _speechToText.listen(
      onResult: (result) {
        setState(() {
          _statusText = result.recognizedWords;
          _processVoiceCommand(_statusText.toLowerCase());
        });
      },
    );
    setState(() => _isListening = true);
  }

  void _stopListening() async {
    await _speechToText.stop();
    setState(() => _isListening = false);
  }

  void _processVoiceCommand(String command) {
    bool targetState = !command.contains(
      "off",
    ); // Default to true unless "off" is said

    for (int i = 0; i < 6; i++) {
      if (command.contains("relay $i") || command.contains("relay$i")) {
        FirebaseDatabase.instance.ref("relay$i").set(targetState);
      }
    }
    if (command.contains("all on")) updateAll(true);
    if (command.contains("all of")) updateAll(false);
  }

  void updateAll(bool state) {
    for (int i = 0; i < 6; i++) {
      FirebaseDatabase.instance.ref("relay$i").set(state);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text("Home Control App"),
        actions: [
          IconButton(
            onPressed: () => FirebaseAuth.instance.signOut(),
            icon: const Icon(Icons.power_settings_new),
          ),
        ],
      ),
      // NEW: Voice Command Floating Button
      floatingActionButtonLocation: FloatingActionButtonLocation.centerFloat,
      floatingActionButton: FloatingActionButton(
        onPressed: _speechToText.isNotListening
            ? _startListening
            : _stopListening,
        backgroundColor: _isListening ? Colors.red : Colors.cyanAccent,
        child: Icon(
          _isListening ? Icons.mic : Icons.mic_none,
          color: Colors.black,
        ),
      ),
      body: Column(
        children: [
          // MASTER SWITCH BAR
          Padding(
            padding: const EdgeInsets.all(16.0),
            child: Row(
              children: [
                Expanded(
                  child: ElevatedButton(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.green[700],
                    ),
                    onPressed: () => updateAll(true),
                    child: const Text("ALL ON"),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: ElevatedButton(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.red[700],
                    ),
                    onPressed: () => updateAll(false),
                    child: const Text("ALL OFF"),
                  ),
                ),
              ],
            ),
          ),
          // Status text display for voice
          Text(
            _statusText,
            style: const TextStyle(color: Colors.white54, fontSize: 12),
          ),
          const SizedBox(height: 10),
          // 6-RELAY GRID
          Expanded(
            child: GridView.builder(
              padding: const EdgeInsets.symmetric(horizontal: 10),
              itemCount: 6,
              gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: 2,
              ),
              itemBuilder: (context, index) => RelayTile(index: index),
            ),
          ),
        ],
      ),
    );
  }
}

// --- 3. INDIVIDUAL RELAY TILE (Unchanged) ---
class RelayTile extends StatelessWidget {
  final int index;
  const RelayTile({super.key, required this.index});

  @override
  Widget build(BuildContext context) {
    final ref = FirebaseDatabase.instance.ref("relay$index");
    return StreamBuilder(
      stream: ref.onValue,
      builder: (context, snapshot) {
        bool status = false;
        if (snapshot.hasData && snapshot.data!.snapshot.value != null) {
          status = snapshot.data!.snapshot.value as bool;
        }
        return Card(
          color: status ? Colors.cyan.withValues(alpha: 0.2) : Colors.black45,
          child: InkWell(
            onTap: () => ref.set(!status),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(
                  Icons.lightbulb,
                  color: status ? Colors.cyanAccent : Colors.grey,
                  size: 40,
                ),
                const SizedBox(height: 10),
                Text(
                  "Relay $index",
                  style: const TextStyle(fontWeight: FontWeight.bold),
                ),
                Text(
                  status ? "ACTIVE" : "OFF",
                  style: TextStyle(
                    color: status ? Colors.cyan : Colors.white24,
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}
