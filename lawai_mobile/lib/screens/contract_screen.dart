import 'dart:typed_data';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_markdown/flutter_markdown.dart';
import '../config/constants.dart';
import '../services/api_service.dart';

class ContractScreen extends StatefulWidget {
  const ContractScreen({super.key});

  @override
  State<ContractScreen> createState() => _ContractScreenState();
}

class _ContractScreenState extends State<ContractScreen> {
  final ApiService _apiService = ApiService();
  final ScrollController _scrollController = ScrollController();
  final TextEditingController _questionController = TextEditingController(
    text: "Does this contract violate Indian Contract Act or contain unfair penalty clauses?",
  );

  Uint8List? _selectedFileBytes;
  String? _selectedFileName;
  int? _selectedFileSize;
  bool _isAnalyzing = false;
  String _analysisResult = "";

  final List<String> _suggestedChecks = [
    "Does this contract violate Indian Contract Act or contain unfair penalty clauses?",
    "Is the non-compete or restraint of trade clause enforceable in India?",
    "Check for unfair termination notice period or unilateral penalties.",
    "Does this lease / rental agreement comply with state tenancy laws?",
  ];

  @override
  void dispose() {
    _scrollController.dispose();
    _questionController.dispose();
    super.dispose();
  }

  Future<void> _pickFile() async {
    try {
      final files = await FilePicker.pickFiles(
        type: FileType.custom,
        allowedExtensions: ['pdf'],
      );

      if (files.isNotEmpty) {
        final file = files.first;
        final bytes = await file.xFile.readAsBytes();
        final size = await file.xFile.length();
        setState(() {
          _selectedFileBytes = bytes;
          _selectedFileName = file.name;
          _selectedFileSize = size;
          _analysisResult = "";
        });
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Failed to select file: $e')),
        );
      }
    }
  }

  void _scrollToBottom() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scrollController.hasClients) {
        _scrollController.animateTo(
          _scrollController.position.maxScrollExtent,
          duration: const Duration(milliseconds: 300),
          curve: Curves.easeOut,
        );
      }
    });
  }

  void _startAnalysis() async {
    if (_selectedFileBytes == null || _selectedFileName == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please select a PDF contract first.')),
      );
      return;
    }

    final query = _questionController.text.trim();
    if (query.isEmpty) return;

    setState(() {
      _isAnalyzing = true;
      _analysisResult = "";
    });

    _scrollToBottom();

    try {
      final stream = _apiService.analyzeContract(
        fileBytes: _selectedFileBytes!,
        filename: _selectedFileName!,
        question: query,
      );

      await for (final token in stream) {
        if (!mounted) return;
        setState(() {
          _analysisResult += token;
        });
      }
    } catch (e) {
      setState(() {
        _analysisResult = '⚠️ Error during analysis: $e';
      });
    } finally {
      if (mounted) {
        setState(() {
          _isAnalyzing = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: AppColors.surface,
        elevation: 0,
        title: const Row(
          children: [
            Icon(Icons.description, color: AppColors.accentGold, size: 22),
            SizedBox(width: 10),
            Expanded(
              child: Text(
                'Contract Risk Analyzer',
                style: TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.bold),
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ],
        ),
      ),
      body: SingleChildScrollView(
        controller: _scrollController,
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 40),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Upload Banner
            InkWell(
              onTap: _isAnalyzing ? null : _pickFile,
              borderRadius: BorderRadius.circular(16),
              child: Container(
                padding: const EdgeInsets.all(20),
                decoration: BoxDecoration(
                  color: AppColors.surface,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(
                    color: _selectedFileName != null ? AppColors.accentGold : AppColors.card,
                    width: 1.5,
                  ),
                ),
                child: Column(
                  children: [
                    Icon(
                      _selectedFileName != null ? Icons.check_circle : Icons.upload_file,
                      color: _selectedFileName != null ? AppColors.accentGold : AppColors.textSecondary,
                      size: 40,
                    ),
                    const SizedBox(height: 10),
                    Text(
                      _selectedFileName ?? 'Tap to select PDF Agreement / Contract',
                      style: TextStyle(
                        color: _selectedFileName != null ? Colors.white : AppColors.textSecondary,
                        fontWeight: _selectedFileName != null ? FontWeight.bold : FontWeight.normal,
                        fontSize: 15,
                      ),
                      textAlign: TextAlign.center,
                    ),
                    if (_selectedFileSize != null) ...[
                      const SizedBox(height: 4),
                      Text(
                        'Size: ${(_selectedFileSize! / 1024).toStringAsFixed(1)} KB',
                        style: const TextStyle(color: AppColors.accentGold, fontSize: 12),
                      ),
                    ],
                  ],
                ),
              ),
            ),

            const SizedBox(height: 20),

            // Pre-defined analysis checks with clean wrapping
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Expanded(
                  child: Text(
                    'Common Analysis Checks:',
                    style: TextStyle(color: AppColors.textSecondary, fontSize: 13, fontWeight: FontWeight.w600),
                  ),
                ),
                Text(
                  'Tap to select',
                  style: TextStyle(color: AppColors.accentGold.withValues(alpha: 0.8), fontSize: 11),
                ),
              ],
            ),
            const SizedBox(height: 8),
            ..._suggestedChecks.map((check) {
              final isSelected = _questionController.text.trim() == check.trim();
              return Padding(
                padding: const EdgeInsets.only(bottom: 6),
                child: InkWell(
                  onTap: _isAnalyzing
                      ? null
                      : () {
                          setState(() {
                            _questionController.text = check;
                          });
                        },
                  borderRadius: BorderRadius.circular(10),
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
                    decoration: BoxDecoration(
                      color: isSelected ? AppColors.accentGold.withValues(alpha: 0.12) : AppColors.surface,
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(
                        color: isSelected ? AppColors.accentGold : AppColors.card,
                        width: isSelected ? 1.2 : 1.0,
                      ),
                    ),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.center,
                      children: [
                        Icon(
                          isSelected ? Icons.check_circle : Icons.quickreply_outlined,
                          size: 15,
                          color: isSelected ? AppColors.accentGold : AppColors.textSecondary,
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            check,
                            style: TextStyle(
                              color: isSelected ? Colors.white : AppColors.textPrimary,
                              fontSize: 12,
                              fontWeight: isSelected ? FontWeight.w600 : FontWeight.normal,
                              height: 1.3,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              );
            }),

            const SizedBox(height: 16),

            // Question Input
            TextField(
              controller: _questionController,
              maxLines: 2,
              style: const TextStyle(color: Colors.white, fontSize: 14),
              decoration: InputDecoration(
                filled: true,
                fillColor: AppColors.surface,
                labelText: 'What would you like LawAI to examine?',
                labelStyle: const TextStyle(color: AppColors.textSecondary),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide: const BorderSide(color: AppColors.card),
                ),
                enabledBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide: const BorderSide(color: AppColors.card),
                ),
              ),
            ),

            const SizedBox(height: 16),

            // Analyze Button
            ElevatedButton.icon(
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.accentGold,
                foregroundColor: Colors.black,
                padding: const EdgeInsets.symmetric(vertical: 14),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
              ),
              onPressed: _isAnalyzing ? null : _startAnalysis,
              icon: _isAnalyzing
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(strokeWidth: 2, color: Colors.black),
                    )
                  : const Icon(Icons.analytics_outlined),
              label: Text(
                _isAnalyzing ? 'Analyzing with Indian Law...' : 'Analyze Contract',
                style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15),
              ),
            ),

            const SizedBox(height: 24),

            // Analysis Result Container
            if (_analysisResult.isNotEmpty || _isAnalyzing) ...[
              Row(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  const Expanded(
                    child: Text(
                      'Legal Findings & Indian Law Review:',
                      style: TextStyle(color: Colors.white, fontSize: 15, fontWeight: FontWeight.bold),
                    ),
                  ),
                  if (_isAnalyzing) ...[
                    const SizedBox(width: 8),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                      decoration: BoxDecoration(
                        color: AppColors.accentGold.withValues(alpha: 0.2),
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(
                          color: AppColors.accentGold.withValues(alpha: 0.4),
                          width: 1,
                        ),
                      ),
                      child: const Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          SizedBox(
                            width: 10,
                            height: 10,
                            child: CircularProgressIndicator(strokeWidth: 1.5, color: AppColors.accentGold),
                          ),
                          SizedBox(width: 6),
                          Text(
                            'Live Analysis',
                            style: TextStyle(color: AppColors.accentGold, fontSize: 11, fontWeight: FontWeight.bold),
                          ),
                        ],
                      ),
                    ),
                  ],
                ],
              ),
              const SizedBox(height: 10),
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: AppColors.aiBubble,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: AppColors.card),
                ),
                child: _analysisResult.isEmpty
                    ? const Row(
                        crossAxisAlignment: CrossAxisAlignment.center,
                        children: [
                          SizedBox(
                            width: 16,
                            height: 16,
                            child: CircularProgressIndicator(strokeWidth: 2, color: AppColors.accentGold),
                          ),
                          SizedBox(width: 12),
                          Expanded(
                            child: Text(
                              'Reading contract clauses and matching Indian statutes...',
                              style: TextStyle(
                                color: AppColors.accentGold,
                                fontSize: 13,
                                height: 1.3,
                              ),
                            ),
                          ),
                        ],
                      )
                    : Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          MarkdownBody(
                            data: _analysisResult,
                            selectable: true,
                            styleSheet: MarkdownStyleSheet(
                              p: const TextStyle(color: AppColors.textPrimary, fontSize: 14.5, height: 1.5),
                              strong: const TextStyle(color: AppColors.accentGold, fontWeight: FontWeight.bold),
                              h1: const TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.bold),
                              h2: const TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.bold),
                            ),
                          ),
                          if (_isAnalyzing) ...[
                            const SizedBox(height: 14),
                            const Row(
                              children: [
                                SizedBox(
                                  width: 12,
                                  height: 12,
                                  child: CircularProgressIndicator(strokeWidth: 2, color: AppColors.accentGold),
                                ),
                                SizedBox(width: 8),
                                Expanded(
                                  child: Text(
                                    'Streaming analysis & citations...',
                                    style: TextStyle(
                                      color: AppColors.accentGold,
                                      fontSize: 12,
                                      fontStyle: FontStyle.italic,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ],
                      ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
