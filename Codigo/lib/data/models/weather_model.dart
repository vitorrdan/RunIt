// lib/data/models/weather_model.dart

// Modelo de dados para a resposta "One Call" da API OpenWeatherMap.
// - Agrega os dados relevantes da API (clima atual e previsão horária) em um único DTO
//   (OneCallWeatherModel) para uso pela camada de serviço (WeatherService) e pela UI.
// - Fornece factories de parsing (fromJson) com validações básicas de formato,
//   lançando FormatException quando campos esperados não existem.
// - Representa submodelos (CurrentWeather, HourlyWeather) com os campos usados pela aplicação.

// --- Classe Principal ---
class OneCallWeatherModel {
  final CurrentWeather current;
  final List<HourlyWeather> hourly;

  OneCallWeatherModel({
    required this.current,
    required this.hourly,
  });

  factory OneCallWeatherModel.fromJson(Map<String, dynamic> json) {
    if (json['current'] == null || json['hourly'] == null) {
      throw FormatException("Dados 'current' ou 'hourly' não encontrados no JSON.");
    }
    
    List<HourlyWeather> hourlyList = (json['hourly'] as List)
        .map((hourlyJson) => HourlyWeather.fromJson(hourlyJson))
        .toList();

    return OneCallWeatherModel(
      current: CurrentWeather.fromJson(json['current']),
      hourly: hourlyList,
    );
  }
}

// --- Sub-Modelo: Clima Atual (AGORA COM TODOS OS CAMPOS) ---
class CurrentWeather {
  final double temp;        
  final double feels_like;  
  final double uvi;         
  final int dt;           
  final int sunrise;      
  final int sunset;       
  final int weatherId;    
  final String weatherMain; 
  final String description; 
  final String icon;        
  final int humidity;     
  final int pressure;     
  final int visibility;     
  final double wind_speed;  

  CurrentWeather({
    required this.temp,
    required this.feels_like, 
    required this.uvi,
    required this.dt,
    required this.sunrise,
    required this.sunset,
    required this.weatherId,
    required this.weatherMain, 
    required this.description,
    required this.icon,
    required this.humidity,
    required this.pressure,
    required this.visibility, 
    required this.wind_speed, 
  });

  factory CurrentWeather.fromJson(Map<String, dynamic> json) {
    if (json['weather'] == null || json['weather'].isEmpty) {
      throw FormatException("Dados 'weather' não encontrados no 'current'.");
    }
    
    return CurrentWeather(
      temp: (json['temp'] as num).toDouble(),
      feels_like: (json['feels_like'] as num).toDouble(), 
      uvi: (json['uvi'] as num).toDouble(),
      dt: json['dt'] as int,
      sunrise: json['sunrise'] as int,
      sunset: json['sunset'] as int,
      weatherId: json['weather'][0]['id'] as int,
      weatherMain: json['weather'][0]['main'] as String, 
      description: json['weather'][0]['description'] as String,
      icon: json['weather'][0]['icon'] as String,
      humidity: json['humidity'] as int,
      pressure: json['pressure'] as int,
      visibility: json['visibility'] as int, 
      wind_speed: (json['wind_speed'] as num).toDouble(), 
    );
  }
  
  bool get isDayTime => dt > sunrise && dt < sunset;
}

// --- Sub-Modelo: Previsão por Hora (AGORA COM TODOS OS CAMPOS) ---
class HourlyWeather {
  final int dt;       
  final double temp;  
  final double feels_like;  
  final double pop;   
  final int weatherId;
  final String weatherMain; 
  final int humidity; 
  final double wind_speed;  

  HourlyWeather({
    required this.dt,
    required this.temp,
    required this.feels_like, 
    required this.pop,
    required this.weatherId,
    required this.weatherMain, 
    required this.humidity,
    required this.wind_speed, 
  });

  factory HourlyWeather.fromJson(Map<String, dynamic> json) {
     if (json['weather'] == null || json['weather'].isEmpty) {
      throw FormatException("Dados 'weather' não encontrados no 'hourly'.");
    }
    
    return HourlyWeather(
      dt: json['dt'] as int,
      temp: (json['temp'] as num).toDouble(),
      feels_like: (json['feels_like'] as num).toDouble(), 
      pop: (json['pop'] as num?)?.toDouble() ?? 0.0,
      weatherId: json['weather'][0]['id'] as int,
      weatherMain: json['weather'][0]['main'] as String, 
      humidity: json['humidity'] as int,
      wind_speed: (json['wind_speed'] as num).toDouble(), 
    );
  }
}