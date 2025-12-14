import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;

void main() {
  runApp(SciExAIApp());
}

class SciExAIApp extends StatelessWidget {
  const SciExAIApp({super.key});

  @override
  Widget build(BuildContext ctx) {
    return MaterialApp(
      title: "SciExAI",
      debugShowCheckedModeBanner: false,
      theme: ThemeData.dark().copyWith(
        scaffoldBackgroundColor: const Color(0xFF181A2F),
        colorScheme: const ColorScheme.dark(primary: Colors.deepPurple),
      ),
      home: ChatScrn(),
    );
  }
}

//  message model

class ChatMsg {
  final String role;
  final String text;
  final List<String> refs;
  final String? modelUsed;
  final bool flagged;
  final String? whyFlagged;

  const ChatMsg({
    required this.role,
    required this.text,
    this.refs = const [],
    this.modelUsed,
    this.flagged = false,
    this.whyFlagged,
  });

  Map<String, dynamic> toJson() => {"role": role, "content": text};

  ChatMsg copyWith({bool? flagged, String? whyFlagged}) {
    return ChatMsg(
      role: role,
      text: text,
      refs: refs,
      modelUsed: modelUsed,
      flagged: flagged ?? this.flagged,
      whyFlagged: whyFlagged ?? this.whyFlagged,
    );
  }
}


//  main chat screen

class ChatScrn extends StatefulWidget {
  const ChatScrn({super.key});

  @override
  State<ChatScrn> createState() => _ChatScrnState();
}

class _ChatScrnState extends State<ChatScrn> {
  final TextEditingController txtCntrl = TextEditingController();
  final ScrollController scrCntrlr = ScrollController();
  List<ChatMsg> msgs = [
    const ChatMsg(
      role: "assistant",
      text:
      "Hey, I'm SciExAI. I explain scientific concepts for AI/ML researchers with citations and multi-model verification.",
    )
  ];
  bool loading = false;
  bool multi = false;

  static const anthropicApiKey = '';
  static const openai_api = '';
  static const sheetUrl = '';

  @override
  void dispose() {
    txtCntrl.dispose();
    scrCntrlr.dispose();
    super.dispose();
  }

  Future<void> sendMsg() async {
    var userIn = txtCntrl.text.trim();
    if (userIn == "" || loading) return;
    setState(() {
      msgs.add(ChatMsg(role: 'user', text: userIn));
      loading = true;
    });
    txtCntrl.clear();
    scrollBottom();

    try {
      var claude = await _askClaude(userIn);
      ChatMsg? gpt;
      if (multi && openai_api.isNotEmpty) {
        gpt = await _askGPT(userIn);
      }
      var reply = gpt == null
          ? claude
          : ChatMsg(
        role: 'assistant',
        text:
        "🤖 MULTI-MODEL COMPARISON:\n\n--- Claude Sonnet 4 ---\n${claude.text}\n\n--- GPT-4 ---\n${gpt.text}",
        refs: {...claude.refs, ...gpt.refs}.toList(),
        modelUsed: "Multi-Model",
      );
      setState(() {
        msgs.add(reply);
        loading = false;
      });
    } catch (err) {
      setState(() {
        msgs.add(ChatMsg(role: "assistant", text: "Error: $err"));
        loading = false;
      });
    }

    scrollBottom();
  }

  Future<ChatMsg> _askClaude(String prompt) async {
    final r = await http.post(
      Uri.parse("https://api.anthropic.com/v1/messages"),
      headers: {
        "Content-Type": "application/json",
        "x-api-key": anthropicApiKey,
        "anthropic-version": "2023-06-01",
      },
      body: jsonEncode({
        "model": "claude-sonnet-4-20250514",
        "max_tokens": 2000,
        "system": '''
You are SciExAI, a science explainer for AI/ML researchers.

Format your response like this:
- You must cite sources for every specific scientific claim.
- Make a claim
- Immediately cite source in [brackets] like [Nature 2023] or [Levinthal 1969]
- For well-known facts, use [Textbook knowledge]
- For uncertain info, explicitly say "I'm not certain, but..."

Guidelines:
- Connect concepts to ML/AI (optimization, gradients, latent spaces)
- Assume the user is not a complete beginner, they are from computer science background and have knowledge on linear algebra, optimization
- The response should not be for a 5-year-old and should not be for a pure science researcher
- Assume the user has science knowledge till high school but is a PhD-level AI expert
- Be technically accurate
- Include at least 3–5 citations per response
- List all sources at the end under "Sources:"

Example:
"Proteins fold to minimize free energy [Anfinsen 1973]. This is analogous to gradient descent in neural networks [Textbook knowledge]."

Sources:
- Anfinsen 1973: Principles of protein folding
- Textbook knowledge: Standard ML optimization
''',
        "messages": msgs.map((m) => m.toJson()).toList()
          ..add({"role": "user", "content": prompt}),
      }),
    );

    if (r.statusCode != 200) {
      throw Exception("Claude err code: ${r.statusCode}");
    }

    final dat = jsonDecode(r.body);
    final cont = (dat['content'] as List)
        .where((e) => e['type'] == 'text')
        .map((e) => e['text'])
        .join('\n');

    return ChatMsg(
      role: "assistant",
      text: cont,
      refs: _extractRefs(cont),
      modelUsed: "Claude Sonnet 4",
    );
  }

  Future<ChatMsg> _askGPT(String q) async {
    final res = await http.post(
      Uri.parse("https://api.openai.com/v1/chat/completions"),
      headers: {
        "Authorization": "Bearer $openai_api",
        "Content-Type": "application/json"
      },
      body: jsonEncode({
        "model": "gpt-4",
        "messages": [
          {
            "role": "system",
            "content": '''
You are SciExAI, a science explainer for AI/ML researchers.

Format your response like this:
- You must cite sources for every specific scientific claim.
- Make a claim
- Immediately cite source in [brackets] like [Nature 2023] or [Levinthal 1969]
- For well-known facts, use [Textbook knowledge]
- For uncertain info, explicitly say "I'm not certain, but..."

Guidelines:
- Connect concepts to ML/AI (optimization, gradients, latent spaces)
- Assume the user is not a complete beginner, they are from computer science background and have knowledge on linear algebra, optimization
- The response should not be for a 5-year-old and should not be for a pure science researcher
- Assume the user has science knowledge till high school but is a PhD-level AI expert
- Be technically accurate
- Include at least 3–5 citations per response
- List all sources at the end under "Sources:"
''',
          },
          {"role": "user", "content": q}
        ],
      }),
    );

    if (res.statusCode != 200) {
      throw Exception("GPT API issue ${res.statusCode}");
    }

    final data = jsonDecode(res.body);
    final t = data["choices"][0]["message"]["content"];
    return ChatMsg(
      role: "assistant",
      text: t,
      refs: _extractRefs(t),
      modelUsed: "GPT-4",
    );
  }

  List<String> _extractRefs(String txt) {
    final reg = RegExp(r'\[([^\]]+)\]');
    return reg.allMatches(txt).map((m) => m.group(1) ?? '').toSet().toList();
  }

  void scrollBottom() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (scrCntrlr.hasClients) {
        scrCntrlr.animateTo(
          scrCntrlr.position.maxScrollExtent,
          duration: Duration(milliseconds: 400),
          curve: Curves.easeOut,
        );
      }
    });
  }

  Future<void> flagMsg(int idx) async {
    const reasons = [
      "Factually wrong",
      "Missing refs",
      "Too simplified",
      "Outdated info",
      "Other"
    ];
    String? why;
    await showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text("🚩 Report"),
        backgroundColor: const Color(0xFF2d3250),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text("Why are you flagging this?"),
            for (var r in reasons)
              RadioListTile<String>(
                title: Text(r),
                value: r,
                groupValue: why,
                onChanged: (val) {
                  why = val;
                  (ctx as Element).markNeedsBuild(); // slightly hacky
                },
              ),
          ],
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text("Cancel")),
          ElevatedButton(
            onPressed: why == null
                ? null
                : () async {
              var updated = msgs[idx]
                  .copyWith(flagged: true, whyFlagged: why ?? "Unknown");
              setState(() => msgs[idx] = updated);
              await logFlag(updated);
              if (context.mounted) Navigator.pop(ctx);
            },
            style: ElevatedButton.styleFrom(backgroundColor: Colors.orange),
            child: const Text("Submit"),
          )
        ],
      ),
    );
  }

  Future<void> logFlag(ChatMsg m) async {
    if (sheetUrl == '') return;
    try {
      await http.post(Uri.parse(sheetUrl),
          headers: {"Content-Type": "application/json"},
          body: jsonEncode({
            "time": DateTime.now().toIso8601String(),
            "reason": m.whyFlagged,
            "model": m.modelUsed,
            "msg": m.text,
            "refs": m.refs.join(", ")
          }));
    } catch (err) {
      debugPrint("Sheet log fail: $err");
    }
  }

  @override
  Widget build(BuildContext ctx) {
    return Scaffold(
      appBar: AppBar(
        title: const Text("SciExAI"),
        backgroundColor: const Color(0xFF16213e),
        actions: [
          Row(children: [
            const Text("Multi-Model", style: TextStyle(fontSize: 12)),
            Switch(
              value: multi,
              onChanged: (val) => setState(() => multi = val),
            )
          ])
        ],
      ),
      body: Column(
        children: [
          Expanded(
            child: ListView.builder(
              controller: scrCntrlr,
              padding: const EdgeInsets.all(14),
              itemCount: msgs.length + (loading ? 1 : 0),
              itemBuilder: (c, i) {
                if (loading && i == msgs.length) return const LoadingBubble();
                var m = msgs[i];
                var user = m.role == "user";
                return Column(
                  crossAxisAlignment:
                  user ? CrossAxisAlignment.end : CrossAxisAlignment.start,
                  children: [
                    MsgBubble(m: m, isUser: user, onFlag: () => flagMsg(i)),
                    const SizedBox(height: 10),
                  ],
                );
              },
            ),
          ),
          bottomBar(),
        ],
      ),
    );
  }

  Widget bottomBar() {
    return Container(
      padding: const EdgeInsets.all(12),
      color: const Color(0xFF16213e),
      child: Row(children: [
        Expanded(
            child: TextField(
              controller: txtCntrl,
              onSubmitted: (_) => sendMsg(),
              decoration: InputDecoration(
                  hintText: "Ask about science...",
                  hintStyle: TextStyle(color: Colors.grey[400]),
                  filled: true,
                  fillColor: const Color(0xFF0f1624),
                  border:
                  OutlineInputBorder(borderRadius: BorderRadius.circular(20))),
            )),
        const SizedBox(width: 10),
        CircleAvatar(
            backgroundColor: Colors.blue[700],
            child: IconButton(
                onPressed: loading ? null : sendMsg,
                icon: const Icon(Icons.send, color: Colors.white)))
      ]),
    );
  }
}

// UI parts

class MsgBubble extends StatelessWidget {
  final ChatMsg m;
  final bool isUser;
  final VoidCallback? onFlag;

  const MsgBubble({super.key, required this.m, required this.isUser, this.onFlag});

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 6),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: isUser
            ? Colors.blue[700]
            : (m.flagged ? Colors.orange[800] : const Color(0xFF2d3250)),
        borderRadius: BorderRadius.circular(10),
        border: m.flagged
            ? Border.all(color: Colors.orangeAccent, width: 2)
            : null,
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        if (m.flagged)
          Row(children: [
            const Icon(Icons.flag, color: Colors.orange, size: 14),
            Text("  Flagged: ${m.whyFlagged ?? ""}",
                style: const TextStyle(color: Colors.orange, fontSize: 12))
          ]),
        Text(m.text, style: const TextStyle(color: Colors.white)),
        if (m.modelUsed != null)
          Padding(
            padding: const EdgeInsets.only(top: 4),
            child: Text("🤖 ${m.modelUsed}",
                style: TextStyle(color: Colors.grey[400], fontSize: 10)),
          ),
        if (m.refs.isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(top: 4),
            child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text("Sources:",
                      style: TextStyle(
                          color: Colors.grey, fontWeight: FontWeight.bold)),
                  for (var s in m.refs)
                    Text("• $s",
                        style:
                        const TextStyle(color: Colors.grey, fontSize: 11))
                ]),
          ),
        if (!isUser)
          Row(mainAxisSize: MainAxisSize.min, children: [
            IconButton(
                icon: const Icon(Icons.flag_outlined, size: 16),
                onPressed: onFlag),
            IconButton(
                icon: const Icon(Icons.copy, size: 16),
                onPressed: () => ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(
                        content: Text("Copied!"),
                        duration: Duration(milliseconds: 800))))
          ])
      ]),
    );
  }
}

class LoadingBubble extends StatelessWidget {
  const LoadingBubble({super.key});
  @override
  Widget build(BuildContext context) {
    return Align(
        alignment: Alignment.centerLeft,
        child: Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
                color: const Color(0xFF2d3250),
                borderRadius: BorderRadius.circular(12)),
            child: Row(mainAxisSize: MainAxisSize.min, children: [
              const SizedBox(
                  width: 20,
                  height: 20,
                  child: CircularProgressIndicator(strokeWidth: 2)),
              const SizedBox(width: 10),
              Text("Thinking...", style: TextStyle(color: Colors.grey[400]))
            ])));
  }
}
