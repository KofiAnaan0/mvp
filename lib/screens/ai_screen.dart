import 'package:flutter/material.dart';

class TranscriptionScreen extends StatefulWidget {
  final Map<String, dynamic> transcriptionData;

  const TranscriptionScreen({
    super.key,
    required this.transcriptionData,
  });

  @override
  State<TranscriptionScreen> createState() => _TranscriptionScreenState();
}

class _TranscriptionScreenState extends State<TranscriptionScreen>
    with SingleTickerProviderStateMixin {
  late TabController _tabController;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 2, vsync: this);
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  Widget _buildTranscriptionTab() {
    final utterances = widget.transcriptionData['utterances'] as List<dynamic>?;

    if (utterances == null || utterances.isEmpty) {
      return const Center(
        child: Text(
          'No transcription available',
          style: TextStyle(fontSize: 16, color: Colors.grey),
        ),
      );
    }

    return ListView.builder(
      padding: const EdgeInsets.all(20),
      itemCount: utterances.length,
      itemBuilder: (context, index) {
        final utterance = utterances[index];
        final speaker = utterance['speaker'] ?? 'Unknown';
        final text = utterance['text'] ?? '';

        return Padding(
          padding: const EdgeInsets.only(bottom: 20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Speaker $speaker',
                style: const TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                  color: Color(0xFF333333),
                ),
              ),
              const SizedBox(height: 4),
              Text(
                text,
                style: const TextStyle(
                  fontSize: 14,
                  color: Color(0xFF666666),
                  height: 1.5,
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildSummaryTab() {
    final summary = widget.transcriptionData['summary'] as String?;

    return SingleChildScrollView(
      padding: const EdgeInsets.all(20),
      child: Text(
        summary ?? 'No summary available',
        style: const TextStyle(
          fontSize: 14,
          color: Color(0xFF666666),
          height: 1.5,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back, color: Color(0xFF333333)),
          onPressed: () => Navigator.pop(context),
        ),
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(48),
          child: Container(
            color: Colors.white,
            child: TabBar(
              controller: _tabController,
              labelColor: const Color(0xFF1E88A8),
              unselectedLabelColor: const Color(0xFF333333),
              labelStyle: const TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w600,
              ),
              unselectedLabelStyle: const TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w500,
              ),
              indicatorColor: const Color(0xFF1E88A8),
              indicatorWeight: 3,
              tabs: const [
                Tab(text: 'Transcription'),
                Tab(text: 'Summary'),
              ],
            ),
          ),
        ),
      ),
      body: TabBarView(
        controller: _tabController,
        children: [
          _buildTranscriptionTab(),
          _buildSummaryTab(),
        ],
      ),
    );
  }
}