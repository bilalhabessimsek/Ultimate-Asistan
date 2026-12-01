import 'dart:io';

import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../services/file_io.dart';
import '../services/local_music.dart';
import '../widgets/app_background.dart';

/// Profil, görünüm, müzik kaynağı ve senkron durumunu gösterir.
class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key});

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  final _fileIo = FileIo();
  final _music = LocalMusicService();

  String? _profilePath;
  String _name = '';
  String? _backgroundPath;
  List<MusicFolder> _folders = const [];
  bool _hasPermission = false;
  bool? _syncOn;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final prefs = await SharedPreferences.getInstance();
    final folders = await _music.getMusicFolders();
    final hasPermission = await _music.hasPermission();
    bool? syncOn;
    try {
      syncOn = Supabase.instance.client.auth.currentUser != null;
    } catch (_) {
      syncOn = null;
    }
    if (!mounted) return;
    setState(() {
      _profilePath = prefs.getString('profile_image_path');
      _name = prefs.getString('user_display_name') ?? '';
      _backgroundPath = AppBackground.path.value;
      _folders = folders;
      _hasPermission = hasPermission;
      _syncOn = syncOn;
    });
  }

  Future<void> _pickProfileImage() async {
    final path = await _fileIo.pickImage();
    if (path == null) return;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('profile_image_path', path);
    if (mounted) setState(() => _profilePath = path);
  }

  Future<void> _editName() async {
    final controller = TextEditingController(text: _name);
    final saved = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: const Color(0xFF161B22),
        title: const Text('Görünen ad', style: TextStyle(color: Colors.white)),
        content: TextField(
          controller: controller,
          autofocus: true,
          style: const TextStyle(color: Colors.white),
          decoration: const InputDecoration(
            hintText: 'Ad',
            filled: true,
            fillColor: Color(0xFF0D1117),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('İptal'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, controller.text.trim().toUpperCase()),
            child: const Text('Kaydet'),
          ),
        ],
      ),
    );
    if (saved == null || saved.isEmpty) return;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('user_display_name', saved);
    if (mounted) setState(() => _name = saved);
  }

  Future<void> _pickBackground() async {
    final path = await _fileIo.pickImage();
    if (path == null) return;
    await AppBackground.setPath(path);
    if (mounted) setState(() => _backgroundPath = path);
  }

  Future<void> _clearBackground() async {
    await AppBackground.setPath(null);
    if (mounted) setState(() => _backgroundPath = null);
  }

  Widget _card({required String title, required List<Widget> children}) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: const Color(0xFF161B22),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: Colors.white12),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 16,
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 12),
          ...children,
        ],
      ),
    );
  }

  Widget _subtle(String text) => Text(
        text,
        style: const TextStyle(color: Colors.white54, fontSize: 13),
      );

  @override
  Widget build(BuildContext context) {
    final total = _folders.fold<int>(0, (sum, f) => sum + f.count);

    return Scaffold(
      backgroundColor: Colors.transparent,
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'AYARLAR',
                style: TextStyle(
                  color: Colors.white,
                  fontSize: 22,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 20),
              _card(
                title: 'Profil',
                children: [
                  Row(
                    children: [
                      GestureDetector(
                        onTap: _pickProfileImage,
                        child: CircleAvatar(
                          radius: 32,
                          backgroundColor: Colors.white12,
                          backgroundImage: _profilePath != null &&
                                  _profilePath!.isNotEmpty
                              ? FileImage(File(_profilePath!))
                              : null,
                          child: _profilePath == null || _profilePath!.isEmpty
                              ? Text(
                                  _name.isEmpty ? '?' : _name[0],
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontSize: 26,
                                  ),
                                )
                              : null,
                        ),
                      ),
                      const SizedBox(width: 16),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              _name.isEmpty ? 'İsimsiz' : _name,
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 17,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            const SizedBox(height: 6),
                            TextButton(
                              onPressed: _editName,
                              child: const Text('Adı düzenle'),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  _subtle('Profil fotoğrafı için görsele dokun.'),
                ],
              ),
              const SizedBox(height: 14),
              _card(
                title: 'Görünüm',
                children: [
                  Text(
                    _backgroundPath == null ? 'Arkaplan: yok' : 'Arkaplan: seçili',
                    style: const TextStyle(color: Colors.white70, fontSize: 14),
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      ElevatedButton(
                        onPressed: _pickBackground,
                        child: const Text('Arkaplan seç'),
                      ),
                      const SizedBox(width: 12),
                      TextButton(
                        onPressed: _clearBackground,
                        child: const Text('Kaldır'),
                      ),
                    ],
                  ),
                ],
              ),
              const SizedBox(height: 14),
              _card(
                title: 'Müzik',
                children: [
                  _subtle('Kaynak: Cihazın tamamı (MediaStore)'),
                  const SizedBox(height: 10),
                  if (!_hasPermission)
                    _subtle('Ses izni verilmedi')
                  else if (_folders.isEmpty)
                    _subtle('Müzik klasörü bulunamadı')
                  else
                    ..._folders.map(
                      (f) => Padding(
                        padding: const EdgeInsets.symmetric(vertical: 3),
                        child: Text(
                          '${f.path.isEmpty ? 'Kök' : f.path} — ${f.count} parça',
                          style: const TextStyle(
                            color: Colors.white70,
                            fontSize: 13,
                          ),
                        ),
                      ),
                    ),
                  if (_hasPermission && _folders.isNotEmpty) ...[
                    const SizedBox(height: 8),
                    _subtle('Toplam $total parça'),
                  ],
                ],
              ),
              const SizedBox(height: 14),
              _card(
                title: 'Durum',
                children: [
                  _subtle(
                    _syncOn == null
                        ? 'Senkron durumu bilinmiyor'
                        : _syncOn!
                            ? 'Senkron açık'
                            : 'Senkron kapalı',
                  ),
                ],
              ),
              const SizedBox(height: 24),
            ],
          ),
        ),
      ),
    );
  }
}
