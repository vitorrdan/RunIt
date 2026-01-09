// Este arquivo implementa a tela de login, onde os usuários podem inserir
// suas credenciais para acessar o aplicativo.

import 'package:flutter/material.dart';
import 'package:runit/core/navigation/app_router.dart';
import 'package:runit/presentation/screens/main/main_screen.dart';
import 'package:runit/data/repositories/firebase/user_repository.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
// A tela de login.
class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  final _repo = UserRepository();
  bool _isPasswordVisible = false;
  bool _submitting = false;

  // Alterna a visibilidade da senha.
  void _togglePasswordVisibility() {
    setState(() {
      _isPasswordVisible = !_isPasswordVisible;
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        backgroundColor: Colors.transparent,
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.symmetric(horizontal: 24.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const SizedBox(height: 50),
            Image.asset('assets/images/logoEscrita.png', height: 60),
            const SizedBox(height: 50),
            // Campo de texto para o email.
            TextField(
              decoration: InputDecoration(
                labelText: 'Email',
              ),
              keyboardType: TextInputType.emailAddress,
              controller: _emailController,
            ),
            const SizedBox(height: 20),
            // Campo de texto para a senha.
            TextField(
              obscureText: !_isPasswordVisible,
              decoration: InputDecoration(
                labelText: 'Senha',
                suffixIcon: IconButton(
                  icon: Icon(
                    _isPasswordVisible ? Icons.visibility : Icons.visibility_off,
                  ),
                  onPressed: _togglePasswordVisibility,
                ),
              ),
              controller: _passwordController,
            ),
            const SizedBox(height: 40),
            // Botão para entrar no aplicativo.
            ElevatedButton(
              onPressed: _submitting ? null : () async {
                setState(() => _submitting = true);
                try {
                  final u = await _repo.authenticate(_emailController.text.trim(), _passwordController.text);
                  if (u == null) {
                    ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Credenciais inválidas')));
                    return;
                  }
                  await FirebaseFirestore.instance.collection('users').doc(u.id).set({
                    'uid': u.id,
                    'email': _emailController.text.trim(),
                    // Adicione outros campos se quiser (nome, fotoUrl, etc)
                  }, SetOptions(merge: true));
                  final prefs = await SharedPreferences.getInstance();
                  if (u.id != null) await prefs.setString('current_user_uid', u.id!);
                  Navigator.of(context).pushAndRemoveUntil(
                    AppRouter.createFadeRoute(const MainScreen()),
                        (route) => false,
                  );
                } finally {
                  if (mounted) setState(() => _submitting = false);
                }
              },
              child: Text(_submitting ? 'Entrando...' : 'ENTRAR'),
            ),
            const SizedBox(height: 10),
            Center(
              child: GestureDetector(
                onTap: () {
                  final emailController = TextEditingController();

                  showDialog(
                    context: context,
                    builder: (context) {
                      return AlertDialog(
                        title: const Text('Redefinir senha'),
                        content: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Text(
                              'Digite seu e-mail. Enviaremos um link para redefinição de senha:',
                            ),
                            const SizedBox(height: 12),
                            TextField(
                              controller: emailController,
                              keyboardType: TextInputType.emailAddress,
                              decoration: const InputDecoration(
                                labelText: 'Email',
                                border: OutlineInputBorder(),
                              ),
                            ),
                          ],
                        ),
                        actions: [
                          TextButton(
                            onPressed: () => Navigator.pop(context),
                            child: const Text('Cancelar'),
                          ),
                          ElevatedButton(
                            onPressed: () {
                              final email = emailController.text.trim();
                              Navigator.pop(context); // Fecha o popup

                              if (email.isEmpty || !email.contains('@')) {
                                ScaffoldMessenger.of(context).showSnackBar(
                                  const SnackBar(content: Text('Digite um e-mail válido.')),
                                );
                                return;
                              }

                              ScaffoldMessenger.of(context).showSnackBar(
                                SnackBar(content: Text('Um link foi enviado para $email')),
                              );
                            },
                            child: const Text('Enviar'),
                          ),
                        ],
                      );
                    },
                  );
                },

                child:  Text(
                  'Esqueceu a senha?',
                  style: TextStyle(
                    color: Colors.orange,
                    decoration: TextDecoration.underline,
                    fontWeight: FontWeight.w500,
                    fontSize: 18,
                  ),
                ),
              ),
            ),

          ],
        ),
      ),
    );
  }
}