// lib/services/recommendation_service.dart
import 'package:runit/data/models/weather_model.dart'; 
import 'dart:developer'; 

// NOVO MODELO DE DADOS: Agora retorna dados estruturados em vez de uma string única.
class RecommendationData {
  // A dica mais importante (geralmente a que contém a Sensação Térmica)
  final String mainTip; 
  // O restante das dicas do clima atual (para mostrar no rodapé, se necessário)
  final List<String> secondaryTips; 
  // Alertas de previsão para as próximas horas (preenche a seção de previsão)
  final List<String> predictionTips; 
  // Se for ideal, facilita a lógica de cor do ícone
  final bool isIdeal; 

  RecommendationData({
    required this.mainTip,
    required this.secondaryTips,
    required this.predictionTips,
    this.isIdeal = false,
  });
}

class RecommendationService {

  // ALTERADO: A função agora retorna o objeto estruturado RecommendationData
  RecommendationData getRecommendation(OneCallWeatherModel weather) {
    
    List<String> currentTips = _getCurrentTips(weather.current); 
    List<String> predictionAlerts = _getPredictionAlerts(weather.current, weather.hourly); 

    // --- 1. EXTRAÇÃO DO MAIN TIP ---
    String mainTip = '';
    List<String> secondaryTips = [];
    bool isIdeal = false;
    
    // Tentamos encontrar a dica principal (aquela que contém Sensação/Umidade)
    int mainTipIndex = currentTips.indexWhere((tip) => tip.contains('Sensação:'));

    if (mainTipIndex != -1) {
      mainTip = currentTips[mainTipIndex];
      // Tudo que não é o Main Tip vai para secondaryTips (o resto do corpo)
      secondaryTips = List.from(currentTips)..removeAt(mainTipIndex);
      
      // Verifica se é o clima ideal
      isIdeal = mainTip.contains('Clima ideal!');
    } else if (currentTips.isNotEmpty) {
      // Se não encontrou a Sensação (ex: PERIGO DE TEMPESTADE - que retorna antes),
      // a primeira dica é a mais importante.
      mainTip = currentTips.first;
      secondaryTips = currentTips.sublist(1);
    } else {
      // Caso de fallback (não deve acontecer com sua lógica)
      mainTip = "😊 Clima OK. Detalhes indisponíveis.";
    }


    // --- 2. MONTAGEM DA PREVISÃO ---
    List<String> finalPredictionTips = [];
    if (predictionAlerts.isEmpty) {
      // Mensagem de estabilidade para a seção de previsão
      finalPredictionTips.add("👍 Clima estável. Nenhuma mudança brusca prevista."); 
    } else {
      finalPredictionTips = predictionAlerts;
    }
    
    // --- 3. RETORNO ESTRUTURADO ---
    return RecommendationData(
        mainTip: mainTip,
        secondaryTips: secondaryTips,
        predictionTips: finalPredictionTips,
        isIdeal: isIdeal,
    );
  }

  // --- LÓGICA 1: ÁRVORE DE DECISÃO PARA O CLIMA ATUAL ---
    // A árvore é dividida em duas partes:
    // 1. Dicas do "AGORA" (Current): O que o corredor sente ao sair de casa.
    // 2. Alertas de "PREVISÃO" (Hourly): O que vai mudar durante a corrida.
  List<String> _getCurrentTips(CurrentWeather current) {
    List<String> tips = [];
    
    // Para facilitar, usamos a SENSACÃO TÉRMICA como base
    double comfortTemp = current.feels_like;
    String windSpeedKmH = (current.wind_speed * 3.6).toStringAsFixed(1); // Converte m/s para km/h

    // --- NÓ RAIZ: CONDIÇÕES DE PERIGO IMEDIATO (Deal-breakers) ---
    // (IDs: 2xx=Tempestade, 6xx=Neve/Gelo, 7xx=Atmosfera Adversa)
    
    // 1. TEMPESTADE (Grupo 2xx)
    if (current.weatherId >= 200 && current.weatherId < 300) {
      tips.add("⛈️ PERIGO: TEMPESTADE AGORA (${current.description}). Risco de raios. É altamente recomendável NÃO CORRER.");
      return tips; // Retorna imediatamente. Nenhuma outra dica importa.
    }
    
    if (current.weatherId >= 502 && current.weatherId <= 531) { // Chuva muito forte ou tempestuosa
       tips.add("🌧️ ALERTA: CHUVA MODERADA (${current.description}). Risco de alagamento e visibilidade zero. Considere adiar.");
       // Não retorna, mas é a dica principal.
    }

    // 2. NÉVOA DENSA / POEIRA / FUMAÇA (Grupo 7xx)
    if (current.weatherId >= 700 && current.weatherId < 800) {
      if (current.visibility < 500) { // Visibilidade muito baixa
         tips.add("🌫️ PERIGO: NEBLINA/NÉVOA DENSA. Visibilidade < 500m. Risco de acidentes. Use luzes e roupas MUITO refletivas, ou considere adiar.");
      } else {
         tips.add("🌫️ Atenção: Neblina/Névoa. Visibilidade reduzida (${current.visibility}m). Redobre o cuidado.");
      }
    }

    // --- NÓ 2: CHUVA LEVE/MODERADA (Grupo 5xx) ---
    // (Corrigindo o buraco que você apontou)
    if (current.weatherId >= 500 && current.weatherId <= 501) {
       tips.add("🌦️ CHOVENDO LEVEMENTE (${current.description}). O piso está molhado. Use tênis com boa aderência e cuidado com curvas.");
    }

    // 5. CÉU NUBLADO (Grupos 80X) - CORREÇÃO: Removido o 'return tips;'
    if (current.weatherId >= 803 && current.weatherId <= 804) { // 803: broken clouds, 804: overcast clouds
       tips.add("☁️ Tempo fechado/nublado. Fique atento a possíveis mudanças.");
    }


    // --- NÓ 3: CONFORTO TÉRMICO (Temperatura, Sensação e Umidade) ---
    
    // 3a. Lógica de CALOR (baseado em `feels_like`)
    if (comfortTemp > 35) {
      tips.add("🥵 PERIGO: CALOR EXTREMO! (Sensação: ${comfortTemp.toStringAsFixed(0)}°C). Risco altíssimo de insolação. NÃO CORRA ou faça um treino muito leve e curto, com hidratação constante.");
    } else if (comfortTemp > 30 && current.humidity > 60) {
       tips.add("🥵 CALOR ÚMIDO! (Sensação: ${comfortTemp.toStringAsFixed(0)}°C, ${current.humidity}%). A sensação de abafamento é alta. Corra mais devagar e hidrate-se *constantemente*.");
    } else if (comfortTemp > 30 && current.humidity < 30) {
       // O seu exemplo!
       tips.add("🔥 CALOR SECO! (Sensação: ${comfortTemp.toStringAsFixed(0)}°C, ${current.humidity}%). Risco alto de desidratação rápida. Leve água extra e proteja-se do sol.");
    } else if (comfortTemp > 28) {
       tips.add("☀️ Quente! (Sensação: ${comfortTemp.toStringAsFixed(0)}°C). Leve água e não force o ritmo.");
    }

    // 3b. Lógica de FRIO (baseado em `feels_like`)
    else if (comfortTemp < 0) {
       tips.add("🥶 PERIGO: FRIO EXTREMO! (Sensação: ${comfortTemp.toStringAsFixed(0)}°C). Risco de hipotermia. Proteja todas as extremidades (mãos, orelhas, rosto) e use múltiplas camadas corta-vento.");
    } else if (comfortTemp < 10 && current.humidity > 80) {
       tips.add("🥶 FRIO E ÚMIDO! (Sensação: ${comfortTemp.toStringAsFixed(0)}°C). A sensação térmica é muito baixa. Use roupas que não retenham suor (evite algodão).");
    } else if (comfortTemp < 10) {
       tips.add("🥶 Frio! (Sensação: ${comfortTemp.toStringAsFixed(0)}°C). Aqueça bem o corpo antes de começar e proteja as mãos/orelhas.");
    }

    // 3c. Lógica de "Ideal"
    else if (current.weatherId >= 800 && current.weatherId <= 802){
      tips.add("😊 Clima ideal! (Sensação: ${comfortTemp.toStringAsFixed(0)}°C, ${current.humidity}%). Aproveite a corrida!");
    }


    // --- NÓ 4: LÓGICAS INDEPENDENTES (Vento, UV, Noite) ---

    // 4. Vento (baseado em `wind_speed`)
    // (Nota: 8 m/s é ~29 km/h, que já é bem forte para correr)
    if (current.wind_speed > 8) {
      tips.add("💨 VENTO FORTE! (${windSpeedKmH} km/h). Espere maior resistência (headwind) e sensação de frio. Considere um percurso mais protegido.");
    }

    // 5. Protetor Solar (baseado em UV e se é DIA)
    if (current.isDayTime) {
      if (current.uvi > 8) {
        tips.add("🧴 ALERTA DE UV: Extremo (${current.uvi.toStringAsFixed(0)}). Protetor solar é obrigatório, mesmo se nublado!");
      } else if (current.uvi > 5) {
        tips.add("🧴 Índice UV Alto (${current.uvi.toStringAsFixed(0)}). Não se esqueça do protetor solar.");
      }
    } else {
      // 6. Dica de Noite
      tips.add(" É noite. Se for para a rua, use roupas refletivas para sua segurança.");
    }
    
    return tips;
  }


  // --- LÓGICA 2: ÁRVORE DE DECISÃO PARA A PREVISÃO (Próximas 2-3h) ---
  // MANTIDA IDÊNTICA AO ORIGINAL
  List<String> _getPredictionAlerts(CurrentWeather current, List<HourlyWeather> hourly) {
    List<String> alerts = [];
    
    // Pega as próximas 3 horas (se existirem)
    List<HourlyWeather> next3Hours = hourly.take(3).toList();
    if (next3Hours.isEmpty) return alerts;

    HourlyWeather hour1 = next3Hours[0];
    HourlyWeather? hour2 = (next3Hours.length > 1) ? next3Hours[1] : null;

    // --- 1. Alerta de CHUVA/TEMPESTADE ---
    bool willStorm = false;
    bool willHaveHeavyRain = false; // Chuva forte 
    double maxPop = 0; 

    for (var hour in next3Hours) {
      if (hour.pop > maxPop) maxPop = hour.pop;
      if (hour.weatherId >= 200 && hour.weatherId < 300) willStorm = true;
      if (hour.weatherId >= 502 && hour.weatherId < 600) willHaveHeavyRain = true;
    }
    
    bool willRain = maxPop > 0.5; // 50% de chance
    bool isRainingNow = current.weatherId >= 500 && current.weatherId < 600;

    if (willStorm) {
      alerts.add("⛈️ PERIGO: Risco de TEMPESTADE nas próximas horas. Considere um treino mais curto ou adie.");
    } 
    // CENÁRIO DO SEU LOG: Já está chovendo E a previsão é de CHUVA FORTE
    else if (isRainingNow && willHaveHeavyRain) {
      alerts.add("🌧️ ALERTA: A CHUVA FORTE (ID: ${hour1.weatherId}) deve continuar. Chance de ${ (maxPop * 100).toStringAsFixed(0)}%.");
    }
    // CENÁRIO: Não está chovendo forte agora, MAS VAI chover forte
    else if (!isRainingNow && willHaveHeavyRain) {
      alerts.add("🌧️ ALERTA: Risco de CHUVA FORTE (${ (maxPop * 100).toStringAsFixed(0)}%) se aproximando.");
    }
    // CENÁRIO: Já está chovendo (leve) e VAI CONTINUAR chovendo (leve)
    else if (isRainingNow && willRain) {
      alerts.add("🌦️ PREVISÃO: A chuva deve continuar. Chance de ${ (maxPop * 100).toStringAsFixed(0)}%.");
    }
    // CENÁRIO: NÃO está chovendo agora, mas VAI chover (leve)
    else if (!isRainingNow && willRain) {
      alerts.add("🌦️ PREVISÃO: Risco de chuva (${ (maxPop * 100).toStringAsFixed(0)}%) durante a corrida.");
    }


    // 2. Alerta de MUDANÇA DE TEMPERATURA (baseado em `feels_like`)
    if (hour2 != null) {
      double tempNow = current.feels_like;
      double tempIn2Hours = hour2.feels_like;
      
      if (tempIn2Hours < tempNow - 4) { // Queda de 4°C
        alerts.add("🥶 MUDANÇA BRUSCA: Vai esfriar! A sensação térmica vai cair para ${tempIn2Hours.toStringAsFixed(0)}°C. Leve um agasalho para a volta.");
      } else if (tempIn2Hours > tempNow + 4) { // Aumento de 4°C
        alerts.add("🥵 MUDANÇA BRUSCA: Vai esquentar! A sensação pode subir para ${tempIn2Hours.toStringAsFixed(0)}°C. Garanta a hidratação.");
      }
    }
    
    // 3. Alerta de VENTO AUMENTANDO
    if (hour1.wind_speed > current.wind_speed + 3) { // Aumento de +3 m/s
      alerts.add("💨 O VENTO VAI AUMENTAR (${(hour1.wind_speed * 3.6).toStringAsFixed(0)} km/h) na próxima hora.");
    }

    return alerts;
  }
}