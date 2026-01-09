//Este arquivo implementa a tela de notificações do aplicativo

import 'package:flutter/material.dart';
import 'package:runit/core/theme/app_colors.dart';
import 'package:runit/presentation/screens/main/main_screen.dart';
import 'package:runit/presentation/widgets/main_bottom_nav_bar.dart';
import 'package:runit/presentation/screens/run/run_page.dart';

// Enum para os tipos de notificação necessários
enum NotificationType { message, appAlert }

// Modelo para estruturar cada notificação
class NotificationModel {
  final NotificationType type;
  final String username;
  final String message;
  final String time;
  final String userImagePath;

  const NotificationModel({
    required this.type,
    required this.username,
    required this.message,
    required this.time,
    required this.userImagePath,
  });
}

//Dados ficticios para placeholder:
const List<NotificationModel> _notifications = [
  NotificationModel(
    type: NotificationType.message,
    username: 'Daniel',
    message: 'enviou uma mensagem em "Corrida".',
    time: 'há 10 min',
    userImagePath: 'assets/images/daniel_icon.png',
  ),
  NotificationModel(
    type: NotificationType.appAlert,
    username: 'Run It',
    message: 'Sua meta semanal foi atualizada!',
    time: 'ontem',
    userImagePath: 'assets/images/logo.png',
  ),
  NotificationModel(
    type: NotificationType.message,
    username: 'Alessandra',
    message: 'respondeu na comunidade "Faculdade".',
    time: 'há 1h',
    userImagePath: 'assets/images/ale.png',
  ),
  NotificationModel(
    type: NotificationType.message,
    username: 'Marcella',
    message: 'enviou uma mensagem em "Caminhada".',
    time: 'há 3h',
    userImagePath: 'assets/images/marcela.png',
  ),
];

class NotificationScreen extends StatelessWidget {
  const NotificationScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        backgroundColor: AppColors.lightBackground,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back, color: Colors.black),
          onPressed: () => Navigator.pop(context),
        ),
        title: const Text(
          "Notificações",
          style: TextStyle(color: Colors.black, fontWeight: FontWeight.bold),
        ),
        centerTitle: true,
        actions: const [
          Padding(
            padding: EdgeInsets.only(right: 16),
            child: Icon(Icons.notifications, color: Colors.black),
          ),
        ],
      ),
      body: Container(
        color: AppColors.lightBackground,
        child: ListView.builder(
          padding: const EdgeInsets.all(16),
          itemCount: _notifications.length,
          itemBuilder: (context, index) {
            final notification = _notifications[index];
            return Card(
              color:AppColors.white,
              margin: const EdgeInsets.only(bottom: 12),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
              elevation: 3,
              child: ListTile(
                leading: CircleAvatar(
                  radius: 25,
                  backgroundImage: AssetImage(notification.userImagePath),
                ),
                title: RichText(
                  text: TextSpan(
                    style: const TextStyle(fontSize: 16, color: Colors.black),
                    children: <TextSpan>[
                      TextSpan(
                        text: '${notification.username} ',
                        style: const TextStyle(fontWeight: FontWeight.bold),
                      ),
                      TextSpan(text: notification.message),
                    ],
                  ),
                ),
                subtitle: Text(notification.time),
              ),
            );
          },
        ),
      ),

      //Bottom nav bar
      floatingActionButton: FloatingActionButton(
        heroTag: 'notifications_run_fab',
        onPressed: () {
          Navigator.of(context).push(
            MaterialPageRoute(builder: (context) => const RunPage()),
          );
        },
        backgroundColor: AppColors.primaryOrange,
        elevation: 4.0,
        shape: const CircleBorder(),
        child: const Icon(Icons.directions_run, color: AppColors.white, size: 28),
      ),
      floatingActionButtonLocation: FloatingActionButtonLocation.centerDocked,
      bottomNavigationBar: MainBottomNavBar(
        currentIndex: -1,
        onItemTapped: (index) {
          Navigator.of(context).pushAndRemoveUntil(
            MaterialPageRoute(
              builder: (context) => MainScreen(initialIndex: index),
            ),
            (Route<dynamic> route) => false,
          );
        },
      ),
    );
  }
}