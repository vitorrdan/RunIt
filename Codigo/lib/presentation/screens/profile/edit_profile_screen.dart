// Arquivo: presentation/screens/profile/edit_profile_screen.dart
// Descrição: Tela de edição de perfil. Carrega o usuário atual e permite
// atualizar nome, localização, telefone, bio e foto de perfil.

import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:runit/core/theme/app_colors.dart';
import 'package:runit/data/models/user_model.dart';
import 'package:runit/data/repositories/firebase/user_repository.dart';
import 'package:shared_preferences/shared_preferences.dart';

class EditProfileScreen extends StatefulWidget {
  const EditProfileScreen({super.key});

  @override
  State<EditProfileScreen> createState() => _EditProfileScreenState();
}

class _EditProfileScreenState extends State<EditProfileScreen> {
  final _repo = UserRepository();
  final _name = TextEditingController();
  final _location = TextEditingController();
  final _phone = TextEditingController();
  final _bio = TextEditingController();
  String? _userId;
  String? _avatarBase64;
  String? _passwordHash; // mantido para update
  String? _email;
  DateTime? _createdAt;
  bool _loading = true;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _loadUser();
  }

  Future<void> _loadUser() async {
    final prefs = await SharedPreferences.getInstance();
    final uid = prefs.getString('current_user_uid');
    if (uid == null) {
      if (mounted) setState(() => _loading = false);
      return;
    }
    final u = await _repo.getUserById(uid);
    if (mounted) {
      setState(() {
        _userId = u?.id;
        _email = u?.email;
        _name.text = u?.name ?? '';
        _location.text = u?.location ?? '';
        _phone.text = u?.phone ?? '';
        _bio.text = u?.bio ?? '';
        _avatarBase64 = u?.avatarBase64;
        _passwordHash = u?.passwordHash;
        _createdAt = u?.createdAt;
        _loading = false;
      });
    }
  }

  Future<void> _pickAvatar() async {
    final file = await ImagePicker().pickImage(source: ImageSource.gallery, maxWidth: 1024, imageQuality: 85);
    if (file == null) return;
    final bytes = await file.readAsBytes();
    if (mounted) setState(() => _avatarBase64 = base64Encode(bytes));
  }

  Future<void> _save() async {
    if (_userId == null || _passwordHash == null || _email == null || _createdAt == null) return;
    setState(() => _saving = true);
    try {
      final user = UserModel(
        id: _userId,
        name: _name.text.trim(),
        email: _email!,
        passwordHash: _passwordHash!,
        createdAt: _createdAt!,
        avatarBase64: _avatarBase64,
        bio: _bio.text.trim().isEmpty ? null : _bio.text.trim(),
        location: _location.text.trim().isEmpty ? null : _location.text.trim(),
        phone: _phone.text.trim().isEmpty ? null : _phone.text.trim(),
      );
      await _repo.updateUser(user);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Perfil atualizado!')));
      Navigator.of(context).pop();
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Editar Perfil')),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : SingleChildScrollView(
        padding: const EdgeInsets.all(24.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
                  Center(
                    child: Stack(
                      alignment: Alignment.bottomRight,
                      children: [
                        CircleAvatar(
                          radius: 60,
                          backgroundColor: Colors.grey.shade200,
                          backgroundImage: _avatarBase64 != null ? MemoryImage(base64Decode(_avatarBase64!)) : null,
                          child: _avatarBase64 == null ? const Icon(Icons.person, size: 60, color: Colors.grey) : null,
                        ),
                        InkWell(
                          onTap: _pickAvatar,
                          child: const CircleAvatar(radius: 20, backgroundColor: AppColors.primaryOrange, child: Icon(Icons.camera_alt, color: Colors.white, size: 18)),
                        )
                      ],
                    ),
                  ),
                  const SizedBox(height: 32),
                  TextField(decoration: const InputDecoration(labelText: 'Nome'), controller: _name),
                  const SizedBox(height: 16),
                  TextField(decoration: const InputDecoration(labelText: 'Localização'), controller: _location),
                  const SizedBox(height: 16),
                  TextField(decoration: const InputDecoration(labelText: 'Telefone'), controller: _phone),
                  const SizedBox(height: 16),
                  TextField(decoration: const InputDecoration(labelText: 'Bio'), controller: _bio, maxLines: 3),
                  const SizedBox(height: 28),
                  ElevatedButton(onPressed: _saving ? null : _save, child: Text(_saving ? 'Salvando...' : 'SALVAR ALTERAÇÕES')),
                ],
              ),
            ),
    );
  }
}

