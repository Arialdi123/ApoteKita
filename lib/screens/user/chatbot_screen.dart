import 'package:flutter/material.dart';
import '../../app/routes.dart';
import '../../app/theme.dart';
import '../../services/medicine_service.dart';

class _BotMessage {
  final String text;
  final bool isUser;
  final DateTime time;

  _BotMessage({required this.text, required this.isUser, required this.time});
}

/// Asisten Virtual / Chatbot ApoteKita untuk menjawab pertanyaan awal
/// seputar keluhan ringan, rekomendasi obat katalog, dan panduan layanan.
class ChatbotScreen extends StatefulWidget {
  const ChatbotScreen({super.key});

  @override
  State<ChatbotScreen> createState() => _ChatbotScreenState();
}

class _ChatbotScreenState extends State<ChatbotScreen> {
  final TextEditingController _inputCtrl = TextEditingController();
  final ScrollController _scrollCtrl = ScrollController();
  final MedicineService _medicineService = MedicineService();

  final List<_BotMessage> _messages = [
    _BotMessage(
      text:
          'Halo! Saya Asisten Virtual ApoteKita. Tanyakan seputar keluhan (demam, batuk, flu, maag), info obat di katalog, atau cara unggah resep dokter.',
      isUser: false,
      time: DateTime.now(),
    ),
  ];

  static const List<String> _quickPrompts = [
    'Obat demam',
    'Obat batuk',
    'Cara unggah resep',
    'Cek interaksi obat',
    'Jam operasional apotek',
  ];

  @override
  void dispose() {
    _inputCtrl.dispose();
    _scrollCtrl.dispose();
    super.dispose();
  }

  void _sendMessage(String raw) {
    final text = raw.trim();
    if (text.isEmpty) return;

    _inputCtrl.clear();
    setState(() {
      _messages.add(_BotMessage(text: text, isUser: true, time: DateTime.now()));
      _messages.add(
        _BotMessage(
          text: _generateReply(text),
          isUser: false,
          time: DateTime.now(),
        ),
      );
    });

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scrollCtrl.hasClients) {
        _scrollCtrl.animateTo(
          _scrollCtrl.position.maxScrollExtent,
          duration: const Duration(milliseconds: 250),
          curve: Curves.easeOut,
        );
      }
    });
  }

  String _generateReply(String query) {
    final q = query.toLowerCase();

    if (q.contains('resep')) {
      return 'Untuk menebus resep dokter:\n1. Buka tab Konsultasi & Resep.\n2. Pilih "Unggah Resep Dokter" dan lampirkan foto resep dari kamera atau galeri.\n3. Apoteker kami akan memvalidasi resep dan Anda bisa langsung checkout setelah disetujui.';
    }
    if (q.contains('interaksi')) {
      return 'Anda bisa memeriksa potensi interaksi antar obat melalui menu "Cek Interaksi Obat" di Beranda. Sistem juga otomatis memeriksa interaksi saat obat ada di keranjang.';
    }
    if (q.contains('jam') || q.contains('buka') || q.contains('operasional')) {
      return 'ApoteKita melayani pemesanan 24 jam melalui aplikasi. Konsultasi chat langsung bersama apoteker tersedia setiap hari pukul 08.00–21.00 WIB.';
    }
    if (q.contains('bayar') || q.contains('pembayaran') || q.contains('cod')) {
      return 'Kami mendukung Transfer Bank BCA, QRIS, DANA, Bayar di Tempat (COD) untuk pengiriman kurir, dan Bayar di Apotek untuk pengambilan langsung.';
    }

    // Cari kecocokan obat di katalog MedicineService
    final matches = _medicineService.medicinesList.where((m) {
      return m.name.toLowerCase().contains(q) ||
          m.category.toLowerCase().contains(q) ||
          m.indication.toLowerCase().contains(q) ||
          m.keywords.any((k) => q.contains(k.toLowerCase()) || k.toLowerCase().contains(q));
    }).take(3).toList();

    if (matches.isNotEmpty) {
      final buffer = StringBuffer(
        'Berikut rekomendasi obat yang tersedia di katalog ApoteKita:\n',
      );
      for (final m in matches) {
        buffer.writeln(
          '• ${m.name} (${m.formattedPrice}) — Stok: ${m.stock}. ${m.indication}',
        );
      }
      buffer.write(
        '\nJika keluhan berlanjut >3 hari atau memiliki alergi obat, silakan konsultasikan langsung dengan Apoteker kami.',
      );
      return buffer.toString();
    }

    return 'Terima kasih atas pertanyaannya. Untuk keluhan spesifik atau dosis personal, silakan lanjutkan ke menu "Konsultasi Apoteker" agar ditangani langsung oleh tenaga kefarmasian kami.';
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        title: const Text('Asisten Virtual ApoteKita'),
        backgroundColor: AppColors.surface,
        foregroundColor: AppColors.textPrimary,
        elevation: 0,
        actions: [
          TextButton.icon(
            onPressed: () => Navigator.pushNamed(context, AppRoutes.catalog),
            icon: const Icon(AppIcons.local_pharmacy, size: 18),
            label: const Text('Katalog'),
          ),
        ],
      ),
      body: Column(
        children: [
          Expanded(
            child: ListView.builder(
              controller: _scrollCtrl,
              padding: const EdgeInsets.all(16),
              itemCount: _messages.length,
              itemBuilder: (context, index) {
                final msg = _messages[index];
                return Align(
                  alignment:
                      msg.isUser ? Alignment.centerRight : Alignment.centerLeft,
                  child: Container(
                    margin: const EdgeInsets.only(bottom: 10),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 10,
                    ),
                    constraints: BoxConstraints(
                      maxWidth: MediaQuery.of(context).size.width * 0.78,
                    ),
                    decoration: BoxDecoration(
                      color: msg.isUser ? AppColors.cyan : AppColors.surface,
                      borderRadius: BorderRadius.circular(16),
                      border: msg.isUser
                          ? null
                          : Border.all(color: AppColors.border),
                    ),
                    child: Text(
                      msg.text,
                      style: TextStyle(
                        color:
                            msg.isUser ? Colors.white : AppColors.textPrimary,
                        fontSize: 13.5,
                        height: 1.4,
                      ),
                    ),
                  ),
                );
              },
            ),
          ),
          SizedBox(
            height: 44,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 16),
              itemCount: _quickPrompts.length,
              separatorBuilder: (_, _) => const SizedBox(width: 8),
              itemBuilder: (context, i) => ActionChip(
                label: Text(
                  _quickPrompts[i],
                  style: const TextStyle(fontSize: 12),
                ),
                onPressed: () => _sendMessage(_quickPrompts[i]),
              ),
            ),
          ),
          const SizedBox(height: 8),
          Container(
            padding: const EdgeInsets.fromLTRB(12, 8, 12, 16),
            color: AppColors.surface,
            child: Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _inputCtrl,
                    onSubmitted: _sendMessage,
                    decoration: InputDecoration(
                      hintText: 'Tanya keluhan atau nama obat...',
                      filled: true,
                      fillColor: AppColors.background,
                      contentPadding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 10,
                      ),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(24),
                        borderSide: BorderSide.none,
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                IconButton.filled(
                  onPressed: () => _sendMessage(_inputCtrl.text),
                  style: IconButton.styleFrom(backgroundColor: AppColors.cyan),
                  icon: const Icon(AppIcons.send_rounded, color: Colors.white),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
