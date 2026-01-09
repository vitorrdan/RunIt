import 'package:flutter/material.dart';
import 'dart:convert';
import 'package:image_picker/image_picker.dart';
import 'package:intl/intl.dart';
import 'package:runit/data/models/user_model.dart';
import 'package:runit/data/repositories/firebase/user_repository.dart';

class RegistrationScreen extends StatefulWidget {
  const RegistrationScreen({super.key});

  @override
  State<RegistrationScreen> createState() => _RegistrationScreenState();
}

class _RegistrationScreenState extends State<RegistrationScreen> {
  final _formKey = GlobalKey<FormState>();
  final _nameController = TextEditingController();
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  final _bioController = TextEditingController();
  final _locationController = TextEditingController();
  final _phoneController = TextEditingController();
  DateTime? _birthdate;
  String? _gender;
  String? _avatarBase64;
  bool _submitting = false;
  final _repo = UserRepository();
  final _dateFmt = DateFormat('dd/MM/yyyy');

  Future<void> _pickAvatar() async {
    final file = await ImagePicker().pickImage(source: ImageSource.gallery, maxWidth: 1024, imageQuality: 85);
    if (file == null) return;
    final bytes = await file.readAsBytes();
    setState(() => _avatarBase64 = base64Encode(bytes));
  }

  Future<void> _pickBirthdate() async {
    final now = DateTime.now();
    final initial = DateTime(now.year - 20, now.month, now.day);
    final first = DateTime(now.year - 100);
    final last = DateTime(now.year - 10);
    final date = await showDatePicker(
      context: context,
      initialDate: _birthdate ?? initial,
      firstDate: first,
      lastDate: last,
      helpText: 'Data de nascimento',
      locale: const Locale('pt', 'BR'),
    );
    if (date != null) setState(() => _birthdate = date);
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _submitting = true);
    try {
      final existing = await _repo.getUserByEmail(_emailController.text.trim());
      if (existing != null) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Email já cadastrado')));
        return;
      }
      final passwordHash = _repo.hashPassword(_passwordController.text);
      final user = UserModel(
        name: _nameController.text.trim(),
        email: _emailController.text.trim(),
        passwordHash: passwordHash,
        createdAt: DateTime.now(),
        avatarBase64: _avatarBase64,
        bio: _bioController.text.trim().isEmpty ? null : _bioController.text.trim(),
        location: _locationController.text.trim().isEmpty ? null : _locationController.text.trim(),
        birthdate: _birthdate,
        gender: _gender,
        phone: _phoneController.text.trim().isEmpty ? null : _phoneController.text.trim(),
      );
      await _repo.createUser(user, plainPassword: _passwordController.text);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Cadastro realizado com sucesso!')));
      Navigator.of(context).pop();
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Cadastro')),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(24.0),
        child: Form(
          key: _formKey,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Center(
                child: Stack(
                  alignment: Alignment.bottomRight,
                  children: [
                    CircleAvatar(
                      radius: 48,
                      backgroundColor: Colors.grey.shade200,
                      backgroundImage: _avatarBase64 != null ? MemoryImage(base64Decode(_avatarBase64!)) : null,
                      child: _avatarBase64 == null ? const Icon(Icons.person, size: 48, color: Colors.grey) : null,
                    ),
                    InkWell(
                      onTap: _pickAvatar,
                      child: const CircleAvatar(radius: 18, child: Icon(Icons.camera_alt)),
                    )
                  ],
                ),
              ),
              const SizedBox(height: 16),
              TextFormField(
                controller: _nameController,
                decoration: const InputDecoration(labelText: 'Nome'),
                validator: (v) => (v ?? '').trim().isEmpty ? 'Informe seu nome' : null,
              ),
              const SizedBox(height: 12),
              TextFormField(controller: _locationController, decoration: const InputDecoration(labelText: 'Localização')),
              const SizedBox(height: 12),
              TextFormField(
                controller: _emailController,
                decoration: const InputDecoration(labelText: 'Email'),
                keyboardType: TextInputType.emailAddress,
                validator: (v) => !(v ?? '').contains('@') ? 'Email inválido' : null,
              ),
              const SizedBox(height: 12),
              Row(children: [
                Expanded(
                  child: InkWell(
                    onTap: _pickBirthdate,
                    child: InputDecorator(
                      decoration: const InputDecoration(labelText: 'Data de nascimento'),
                      child: Text(_birthdate != null ? _dateFmt.format(_birthdate!) : 'Selecionar'),
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: DropdownButtonFormField<String>(
                    value: _gender,
                    items: const [
                      DropdownMenuItem(value: 'Masculino', child: Text('Masculino')),
                      DropdownMenuItem(value: 'Feminino', child: Text('Feminino')),
                      DropdownMenuItem(value: 'Não informar', child: Text('Não informar')),
                    ],
                    onChanged: (v) => setState(() => _gender = v),
                    decoration: const InputDecoration(labelText: 'Gênero'),
                  ),
                ),
              ]),
              const SizedBox(height: 12),
              TextFormField(controller: _phoneController, decoration: const InputDecoration(labelText: 'Telefone')),
              const SizedBox(height: 12),
              TextFormField(
                controller: _passwordController,
                decoration: const InputDecoration(labelText: 'Senha'),
                obscureText: true,
                validator: (v) => (v ?? '').length < 4 ? 'Use pelo menos 4 caracteres' : null,
              ),
              const SizedBox(height: 12),
              TextFormField(controller: _bioController, decoration: const InputDecoration(labelText: 'Bio'), maxLines: 3),
              const SizedBox(height: 20),
              ElevatedButton(onPressed: _submitting ? null : _submit, child: Text(_submitting ? 'Salvando...' : 'CADASTRAR')),
            ],
          ),
        ),
      ),
    );
  }
}