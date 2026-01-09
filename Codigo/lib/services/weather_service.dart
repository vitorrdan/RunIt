// lib/services/weather_service.dart

import 'dart:convert';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:http/http.dart' as http;
import 'package:runit/data/models/weather_model.dart';
import 'dart:developer'; //log
import 'package:flutter/foundation.dart'; // debugPrint
class WeatherService {
  final String? _apiKey = dotenv.env['OPENWEATHERMAP_API_KEY'];

  static const String _baseUrl = 'https://api.openweathermap.org/data/3.0/onecall';


  Future<OneCallWeatherModel> getWeather(double latitude, double longitude) async {
    if (_apiKey == null) {
      throw Exception('Chave da API OpenWeatherMap não encontrada no arquivo .env');
    }

    final Uri uri = Uri.parse('$_baseUrl?lat=$latitude&lon=$longitude&appid=$_apiKey&units=metric&lang=pt_br&exclude=minutely,daily,alerts');

    try {
      final response = await http.get(uri);

      if (response.statusCode == 200) {

        //log
        log('[weather service response] Resposta Json: ${response.body}');
        debugPrint('[weather service RESPONSE] Resposta Json: ${response.body}'); // <-- garante saída no terminal
        final Map<String, dynamic> jsonData = json.decode(response.body);

        return OneCallWeatherModel.fromJson(jsonData);
      } else {
        throw Exception('Falha ao carregar dados do clima: ${response.statusCode} ${response.body}');
      }
    } catch (e) {
      throw Exception('Erro ao buscar dados do clima: $e');
    }
  }
}