import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart' show rootBundle;
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:geolocator/geolocator.dart';
import 'package:runit/core/theme/app_colors.dart';
import 'package:runit/data/models/weather_model.dart';
import 'package:runit/services/weather_service.dart';
import 'package:runit/services/recommendation_service.dart';
import 'dart:ui' as ui;
import 'dart:typed_data';
import 'dart:io';
import 'dart:math';
import 'package:path_provider/path_provider.dart';
import 'package:path/path.dart' as p;
import 'package:runit/data/models/run_model.dart';
import 'package:runit/data/models/run_point_model.dart';
import 'package:runit/data/models/conquered_area_model.dart';
import 'package:runit/data/repositories/firebase/run_repository.dart' as firebase;
import 'package:runit/data/repositories/sqlite/run_repository.dart';
import 'package:runit/data/repositories/sqlite/goal_repository.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:runit/data/repositories/firebase/user_repository.dart';
import 'package:runit/data/models/user_model.dart';
import 'dart:convert';


// Enumeração para gerenciar os diferentes estados da corrida.
enum RunState { notStarted, running, paused }

// Widget principal da página de corrida, que é um StatefulWidget por ter um estado mutável.
class RunPage extends StatefulWidget {
  const RunPage({super.key});

  @override
  State<RunPage> createState() => _RunPageState();
}

class _RunPageState extends State<RunPage> {
  // Completer para obter o GoogleMapController de forma assíncrona.
  final Completer<GoogleMapController> _controller = Completer();
  // Inscrição para o stream de atualizações de posição do geolocator.
  StreamSubscription<Position>? _positionStreamSubscription;
  // Timer para cronometrar a duração da corrida.
  Timer? _timer;

  // Strings para armazenar os estilos JSON dos mapas (escuro e claro).
  String? _darkMapStyle;
  String? _lightMapStyle;

  // Variável para rastrear o estado atual da corrida.
  RunState _runState = RunState.notStarted;
  // Flag para controlar o tema do mapa (escuro/claro).
  bool _isDarkMode = false;
  // Posição inicial da câmera do mapa.
  CameraPosition? _initialCameraPosition;

  // Duração total da corrida.
  Duration _duration = Duration.zero;
  // Distância total percorrida em metros.
  double _distanceInMeters = 0.0;
  // Velocidade atual em metros por segundo.
  double _speedInMps = 0.0;
  // Marcadores e área/usuário
  final Set<Marker> _markers = {};
  final Map<PolygonId, MarkerId> _polygonMarkers = {};
  final Map<PolygonId, double> _polygonAreas = {};
  final Map<PolygonId, String?> _polygonOwnerIds = {};
  final UserRepository _userRepository = UserRepository();
  UserModel? _currentUser;
  // Armazena a última posição geográfica conhecida para cálculo de distância.
  Position? _lastPosition;

  // IA: estado de carregamento e serviços de recomendação/clima
  bool _isLoadingRecommendation = false;
  final WeatherService _weatherService = WeatherService();
  final RecommendationService _recommendationService = RecommendationService();
  bool _isWipingAdmin = false;
  bool _territoryExpanded = false;
  bool _showDomainLayer = true;

  @override
  void initState() {
    super.initState();
    // Inicia a configuração da localização inicial ao criar o widget.
    _setInitialLocation();
  }

  // Configura a localização inicial e o tema do mapa.
  Future<void> _setInitialLocation() async {
    // Carrega os temas do mapa.
    _setInitialMapTheme();
    await _loadCurrentUser();
    await _loadTerritoryClaimsAndRewards();
    // Obtém a posição atual do GPS.
    Position position = await _determinePosition();
    // Atualiza o estado com a posição inicial da câmera se o widget ainda estiver montado.
    if (mounted) {
      setState(() {
        _initialCameraPosition = CameraPosition(
          target: LatLng(position.latitude, position.longitude),
          zoom: 17.5,
        );
      });
      // Carrega polígonos já conquistados de execuções anteriores
      _loadPersistedConqueredAreas();
    }
  }

  // Define o tema inicial do mapa com base nas configurações do dispositivo.
  void _setInitialMapTheme() {
    // Detecta o brilho da plataforma para definir o tema escuro/claro.
    var brightness = SchedulerBinding.instance.window.platformBrightness;
    _isDarkMode = brightness == Brightness.dark;
    // Carrega os arquivos JSON de estilo do mapa dos assets.
    rootBundle
        .loadString('assets/map_style.json')
        .then((s) => _darkMapStyle = s);
    rootBundle
        .loadString('assets/map_style_light.json')
        .then((s) => _lightMapStyle = s);
  }

  Future<void> _loadCurrentUser() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final uid = prefs.getString('current_user_uid');
      if (uid != null) {
        _currentUser = await _userRepository.getUserById(uid);
      }
    } catch (_) {}
  }

  Future<void> _loadTerritoryClaimsAndRewards() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      _territoryBankPoints = prefs.getInt(_territoryBankKey) ?? 0;
      final stored = prefs.getString(_territoryPrefsKey);
      if (stored != null && stored.isNotEmpty) {
        final raw = jsonDecode(stored) as Map<String, dynamic>;
        raw.forEach((key, value) {
          final data = (value as Map).cast<String, dynamic>();
          _territoryClaims[key] = _TerritoryClaim.fromJson(data);
        });
      }
      await _processPassiveYield();
      _rebuildTerritoryPolygons();
      if (mounted) setState(() {});
    } catch (_) {
      // mantém o mapa sem territórios caso haja erro de leitura
    }
  }

  @override
  void dispose() {
    // Cancela a inscrição ao stream e o timer para evitar vazamentos de memória.
    _positionStreamSubscription?.cancel();
    _timer?.cancel();
    super.dispose();
  }

  // Verifica e solicita permissões de localização, retornando a posição atual.
  Future<Position> _determinePosition() async {
    bool serviceEnabled;
    LocationPermission permission;
    // Verifica se os serviços de localização estão ativados.
    serviceEnabled = await Geolocator.isLocationServiceEnabled();
    if (!serviceEnabled)
      return Future.error('Serviços de localização desativados.');
    // Verifica as permissões de localização.
    permission = await Geolocator.checkPermission();
    if (permission == LocationPermission.denied) {
      // Solicita permissão se negada.
      permission = await Geolocator.requestPermission();
      if (permission == LocationPermission.denied)
        return Future.error('Permissão negada.');
    }
    if (permission == LocationPermission.deniedForever)
      return Future.error('Permissão permanentemente negada.');
    // Retorna a posição atual.
    return await Geolocator.getCurrentPosition();
  }

  // Campos para trilha, polígonos e persistência
  final List<LatLng> _pathPoints = [];
  final Set<Polyline> _polylines = {};
  final Set<Polygon> _polygons = {};
  final Set<Polygon> _contestedOverlays = {};
  final List<List<LatLng>> _conqueredPolygons = [];
  // Polígonos criados na sessão atual (para desfazer se não salvar)
  final Set<PolygonId> _currentRunPolygonIds = {};
  int _runSession = 0;
  static const double _perMeterPoints = 0.02; // 20 pts por km
  static const double _perSquareMeterPoints = 0.002; // 1 pt por 500 m²
  // Território: grid, donos e pontos recorrentes
  static const double _territoryCellSizeDeg = 0.002; // ~220m por célula
  static const double _territoryAdjacencyStep = 0.15; // 15% por vizinho
  static const double _territoryAdjacencyCap = 2.0; // limite de multiplicador
  static const double _territoryYieldPerMinuteFactor = 0.01; // 1% do valor-base/min
  static const int _territoryTakeoverBonus = 25;
  static const String _territoryPrefsKey = 'territory_claims_v1';
  static const String _territoryBankKey = 'territory_points_bank_v1';
  bool _mapReady = false;
  final Map<String, _TerritoryClaim> _territoryClaims = {};
  final Map<String, Polygon> _territoryTilePolygons = {};
  final Map<String, BitmapDescriptor> _labelIconCache = {};
  final Set<Polygon> _visibleTerritoryTiles = {};
  final Set<Polygon> _captureFlashOverlays = {};
  final Set<Marker> _visibleTerritoryLabels = {};
  final Set<Marker> _visibleClusterMarkers = {};
  double _lastMapZoom = 17.5;
  final Set<String> _capturedTileKeysThisRun = {};
  int _territoryCapturePoints = 0;
  int _territoryBankPoints = 0;
  int _takeoverCountThisRun = 0;
  // Removido o uso de RepaintBoundary para snapshot; usamos takeSnapshot() do GoogleMapController.
  final RunRepository _runRepository = RunRepository();
  final firebase.FirebaseRunRepository _firebaseRunRepository =
  firebase.FirebaseRunRepository();
  // Inicia ou retoma o rastreamento da corrida.
  Future<void> _startOrResumeTracking() async {
    // Define o estado para 'correndo'.
    setState(() {
      if (_runState == RunState.notStarted) {
        _runSession++;
        _pathPoints.clear();
        _polylines.clear();
        _conqueredPolygons.clear();
        _currentRunPolygonIds.clear();
        _capturedTileKeysThisRun.clear();
        _territoryCapturePoints = 0;
        _takeoverCountThisRun = 0;
      }
      _runState = RunState.running;
    });

    // Ponto inicial imediato para evitar atraso no traçado
    try {
      final pos = await Geolocator.getCurrentPosition();
      final LatLng current = LatLng(pos.latitude, pos.longitude);
      _lastPosition = pos;
      _pathPoints.add(current);
      _updatePolyline();
    } catch (_) {}

    // Inicia o timer para contar a duração.
    _timer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted) setState(() => _duration += const Duration(seconds: 1));
    });

    // Configurações para o stream de localização (alta precisão, filtro de distância).
    const LocationSettings locationSettings = LocationSettings(
      accuracy: LocationAccuracy.high,
      distanceFilter: 3,
    );
    // Inicia o stream para receber atualizações de posição.
    _positionStreamSubscription =
        Geolocator.getPositionStream(locationSettings: locationSettings).listen(
          (Position position) {
            if (mounted) {
              // Atualiza a câmera para a nova posição.
              _updateCameraPosition(position);
              // Atualiza o estado com a nova velocidade e distância.
              setState(() {
                _speedInMps = position.speed;
                if (_lastPosition != null) {
                  _distanceInMeters += Geolocator.distanceBetween(
                    _lastPosition!.latitude,
                    _lastPosition!.longitude,
                    position.latitude,
                    position.longitude,
                  );
                }
                _lastPosition = position;
                // Atualiza trilha e desenho.
                final newPoint = LatLng(position.latitude, position.longitude);
                _pathPoints.add(newPoint);
                _updatePolyline();
                _maybeDetectLoopAndAddPolygon();
              });
            }
          },
        );
  }

  // Pausa o rastreamento da corrida.
  void _pauseTracking() {
    // Define o estado para 'pausado'.
    setState(() => _runState = RunState.paused);
    // Cancela o stream e o timer.
    _positionStreamSubscription?.cancel();
    _timer?.cancel();
  }

  // Interrompe a corrida e exibe um diálogo de confirmação.
  void _stopRun() {
    _pauseTracking();
    showDialog(
      context: context,
      builder: (BuildContext context) => AlertDialog(
        title: const Text('Finalizar Corrida'),
        content: const Text('Você tem certeza que deseja finalizar a corrida?'),
        actions: <Widget>[
          TextButton(
            child: const Text('Cancelar'),
            onPressed: () {
              Navigator.of(context).pop();
              // Se o usuário cancelar, a corrida é retomada se estava pausada.
              if (_runState == RunState.paused) _startOrResumeTracking();
            },
          ),
          TextButton(
            child: const Text(
              'Finalizar',
              style: TextStyle(color: AppColors.accentRed),
            ),
            onPressed: () async {
              Navigator.of(context).pop(); // fecha o diálogo
              await _finalizeAndPersistRun(); // salva e reseta a UI, mas permanece na tela
            },
          ),
        ],
      ),
    );
  }

  // Anima a câmera do mapa para a nova posição do usuário.
  Future<void> _updateCameraPosition(Position position) async {
    final GoogleMapController controller = await _controller.future;
    controller.animateCamera(
      CameraUpdate.newCameraPosition(
        CameraPosition(
          target: LatLng(position.latitude, position.longitude),
          zoom: 17.5,
        ),
      ),
    );
  }

  // Alterna o estilo do mapa entre os modos claro e escuro.
  Future<void> _toggleMapTheme() async {
    final GoogleMapController controller = await _controller.future;
    setState(() {
      _isDarkMode = !_isDarkMode;
      controller.setMapStyle(_isDarkMode ? _darkMapStyle : null);
    });
  }

  void _updatePolyline() {
    if (_pathPoints.isEmpty) return;
    final polyline = Polyline(
      polylineId: const PolylineId('route'),
      points: List<LatLng>.from(_pathPoints),
      color: Colors.blueAccent,
      width: 5,
    );
    _polylines
      ..clear()
      ..add(polyline);
  }

  void _maybeDetectLoopAndAddPolygon() {
    const minPointsForLoop = 12;
    const proximityThresholdM = 20.0;
    if (_pathPoints.length < minPointsForLoop) return;

    final current = _pathPoints.last;
    final int searchUntil = _pathPoints.length - 10;
    int? closeIndex;
    for (int i = 0; i < searchUntil; i++) {
      final prev = _pathPoints[i];
      final d = Geolocator.distanceBetween(
        prev.latitude,
        prev.longitude,
        current.latitude,
        current.longitude,
      );
      if (d <= proximityThresholdM &&
          (_pathPoints.length - i) >= minPointsForLoop) {
        closeIndex = i;
      }
    }
    if (closeIndex == null) return;

    final segment = _pathPoints.sublist(closeIndex, _pathPoints.length);
    if (segment.length < minPointsForLoop) return;
    if (_isSimilarToExistingPolygon(segment)) return;
    final simplified = _simplifyPolygon(segment, tolerance: 0.00005);

    final polygonId = PolygonId(
      'poly_${_runSession}_${_currentRunPolygonIds.length + 1}',
    );
    final polygon = _buildStyledPolygon(
      id: polygonId.value,
      points: simplified,
      isMine: true,
      zIndex: 10,
    );
    _polygons.add(polygon);
    _conqueredPolygons.add(simplified);
    _currentRunPolygonIds.add(polygonId);
    final areaM2 = _computeAreaM2(simplified);
    _polygonAreas[polygonId] = areaM2;
    _polygonOwnerIds[polygonId] = _currentUser?.id;
    _handlePolygonTakeover(polygonId, segment);
    _addAreaMarkerForPolygon(polygonId, segment, ownerId: _currentUser?.id);
  }

  bool _isSimilarToExistingPolygon(List<LatLng> pts) {
    if (_conqueredPolygons.isEmpty) return false;
    final box = _bbox(pts);
    for (final existing in _conqueredPolygons) {
      final ebox = _bbox(existing);
      final near =
          (box[0] - ebox[0]).abs() < 0.0003 &&
          (box[1] - ebox[1]).abs() < 0.0003 &&
          (box[2] - ebox[2]).abs() < 0.0003 &&
          (box[3] - ebox[3]).abs() < 0.0003;
      if (near) return true;
    }
    return false;
  }

  List<double> _bbox(List<LatLng> pts) {
    double minLat = pts.first.latitude, maxLat = pts.first.latitude;
    double minLng = pts.first.longitude, maxLng = pts.first.longitude;
    for (final p in pts) {
      if (p.latitude < minLat) minLat = p.latitude;
      if (p.latitude > maxLat) maxLat = p.latitude;
      if (p.longitude < minLng) minLng = p.longitude;
      if (p.longitude > maxLng) maxLng = p.longitude;
    }
    return [minLat, minLng, maxLat, maxLng];
  }

  double _computeAreaM2(List<LatLng> poly) {
    if (poly.length < 3) return 0.0;
    const double r = 6371000; // Earth's radius in meters
    final lat0 =
        poly.map((e) => e.latitude).reduce((a, b) => a + b) / poly.length;
    final lon0 =
        poly.map((e) => e.longitude).reduce((a, b) => a + b) / poly.length;
    final double cosLat0 = cos(lat0 * (pi / 180));
    double area = 0.0;
    List<ui.Offset> pts = poly
        .map(
          (p) => ui.Offset(
            (p.longitude - lon0) * (pi / 180) * r * cosLat0,
            (p.latitude - lat0) * (pi / 180) * r,
          ),
        )
        .toList();
    for (int i = 0, j = pts.length - 1; i < pts.length; j = i++) {
      area += (pts[j].dx * pts[i].dy) - (pts[i].dx * pts[j].dy);
    }
    return (area.abs() / 2.0);
  }

  LatLng _smoothPoint(LatLng p) {
    if (_pathPoints.length < 2) return p;
    final prev1 = _pathPoints[_pathPoints.length - 1];
    final prev2 = _pathPoints[_pathPoints.length - 2];
    final lat = (p.latitude + prev1.latitude + prev2.latitude) / 3;
    final lng = (p.longitude + prev1.longitude + prev2.longitude) / 3;
    return LatLng(lat, lng);
  }

  Set<String> _tileKeysForPolygon(List<LatLng> polygon) {
    if (polygon.isEmpty) return {};
    final box = _bbox(polygon);
    final startLat =
        (box[0] / _territoryCellSizeDeg).floor() * _territoryCellSizeDeg;
    final endLat =
        (box[2] / _territoryCellSizeDeg).ceil() * _territoryCellSizeDeg;
    final startLng =
        (box[1] / _territoryCellSizeDeg).floor() * _territoryCellSizeDeg;
    final endLng =
        (box[3] / _territoryCellSizeDeg).ceil() * _territoryCellSizeDeg;
    final keys = <String>{};
    for (double lat = startLat; lat <= endLat; lat += _territoryCellSizeDeg) {
      for (double lng = startLng;
          lng <= endLng;
          lng += _territoryCellSizeDeg) {
        final key = _tileKeyForPoint(LatLng(lat, lng));
        final tilePoly = _tileCornersFromBucket(
          (lat / _territoryCellSizeDeg).floor(),
          (lng / _territoryCellSizeDeg).floor(),
        );
        if (_tileIntersectsPolygon(tilePoly, polygon)) {
          keys.add(key);
        }
      }
    }
    return keys;
  }

  String _tileKeyForPoint(LatLng p) {
    final latBucket = (p.latitude / _territoryCellSizeDeg).floor();
    final lngBucket = (p.longitude / _territoryCellSizeDeg).floor();
    return '${latBucket}_$lngBucket';
  }

  LatLng _tileCenterFromKey(String key) {
    final parts = key.split('_');
    if (parts.length != 2) return const LatLng(0, 0);
    final latBucket = double.tryParse(parts[0]) ?? 0;
    final lngBucket = double.tryParse(parts[1]) ?? 0;
    final baseLat = latBucket * _territoryCellSizeDeg;
    final baseLng = lngBucket * _territoryCellSizeDeg;
    return LatLng(
      baseLat + _territoryCellSizeDeg / 2,
      baseLng + _territoryCellSizeDeg / 2,
    );
  }

  double _tileAreaM2(double lat) {
    const double metersPerDegLat = 111320.0;
    final double metersPerDegLng = metersPerDegLat * cos(lat * (pi / 180));
    return (metersPerDegLat * _territoryCellSizeDeg) *
        (metersPerDegLng * _territoryCellSizeDeg);
  }

  List<LatLng> _tileCornersFromBucket(int latBucket, int lngBucket) {
    final baseLat = latBucket * _territoryCellSizeDeg;
    final baseLng = lngBucket * _territoryCellSizeDeg;
    final half = _territoryCellSizeDeg / 2;
    final center = LatLng(baseLat + half, baseLng + half);
    return [
      LatLng(center.latitude - half, center.longitude - half),
      LatLng(center.latitude - half, center.longitude + half),
      LatLng(center.latitude + half, center.longitude + half),
      LatLng(center.latitude + half, center.longitude - half),
    ];
  }

  bool _tileIntersectsPolygon(List<LatLng> tilePoly, List<LatLng> polygon) {
    if (tilePoly.isEmpty || polygon.isEmpty) return false;
    // Quick bbox reject
    final tileBox = _bbox(tilePoly);
    final polyBox = _bbox(polygon);
    final noOverlap = tileBox[2] < polyBox[0] ||
        tileBox[0] > polyBox[2] ||
        tileBox[3] < polyBox[1] ||
        tileBox[1] > polyBox[3];
    if (noOverlap) return false;

    // 1) Any polygon point inside tile
    for (final p in polygon) {
      if (_isPointInsideRect(
        p,
        tileBox[0],
        tileBox[1],
        tileBox[2],
        tileBox[3],
      )) return true;
    }
    // 2) Any tile corner inside polygon
    for (final c in tilePoly) {
      if (_isPointInsidePolygon(c, polygon)) return true;
    }
    // 3) Any edge intersects
    for (int i = 0, j = polygon.length - 1; i < polygon.length; j = i++) {
      final p1 = polygon[j];
      final p2 = polygon[i];
      for (int k = 0; k < tilePoly.length; k++) {
        final t1 = tilePoly[k];
        final t2 = tilePoly[(k + 1) % tilePoly.length];
        if (_segmentsIntersect(p1, p2, t1, t2)) return true;
      }
    }
    return false;
  }

  bool _isPointInsideRect(
    LatLng p,
    double minLat,
    double minLng,
    double maxLat,
    double maxLng,
  ) {
    return p.latitude >= minLat &&
        p.latitude <= maxLat &&
        p.longitude >= minLng &&
        p.longitude <= maxLng;
  }

  double _orientation(LatLng a, LatLng b, LatLng c) {
    return (b.longitude - a.longitude) * (c.latitude - a.latitude) -
        (b.latitude - a.latitude) * (c.longitude - a.longitude);
  }

  double _isLeft(LatLng a, LatLng b, LatLng c) {
    return ((b.longitude - a.longitude) * (c.latitude - a.latitude)) -
        ((b.latitude - a.latitude) * (c.longitude - a.longitude));
  }

  LatLng _intersection(LatLng p1, LatLng p2, LatLng p3, LatLng p4) {
    final double a1 = p2.latitude - p1.latitude;
    final double b1 = p1.longitude - p2.longitude;
    final double c1 = a1 * p1.longitude + b1 * p1.latitude;

    final double a2 = p4.latitude - p3.latitude;
    final double b2 = p3.longitude - p4.longitude;
    final double c2 = a2 * p3.longitude + b2 * p3.latitude;

    final double det = a1 * b2 - a2 * b1;
    if (det.abs() < 1e-12) return p2;
    final double x = (b2 * c1 - b1 * c2) / det;
    final double y = (a1 * c2 - a2 * c1) / det;
    return LatLng(y, x);
  }

  bool _onSegment(LatLng a, LatLng b, LatLng c) {
    return c.latitude <= max(a.latitude, b.latitude) + 1e-12 &&
        c.latitude + 1e-12 >= min(a.latitude, b.latitude) &&
        c.longitude <= max(a.longitude, b.longitude) + 1e-12 &&
        c.longitude + 1e-12 >= min(a.longitude, b.longitude);
  }

  bool _segmentsIntersect(LatLng p1, LatLng q1, LatLng p2, LatLng q2) {
    final o1 = _orientation(p1, q1, p2);
    final o2 = _orientation(p1, q1, q2);
    final o3 = _orientation(p2, q2, p1);
    final o4 = _orientation(p2, q2, q1);

    if ((o1 > 0 && o2 < 0 || o1 < 0 && o2 > 0) &&
        (o3 > 0 && o4 < 0 || o3 < 0 && o4 > 0)) {
      return true;
    }
    // Colinear cases
    if (o1.abs() < 1e-12 && _onSegment(p1, q1, p2)) return true;
    if (o2.abs() < 1e-12 && _onSegment(p1, q1, q2)) return true;
    if (o3.abs() < 1e-12 && _onSegment(p2, q2, p1)) return true;
    if (o4.abs() < 1e-12 && _onSegment(p2, q2, q1)) return true;
    return false;
  }

  int _tileYieldPerMinute(String key) {
    final center = _tileCenterFromKey(key);
    final basePoints =
        max(5, (_tileAreaM2(center.latitude) * _perSquareMeterPoints).round());
    return max(1, (basePoints * _territoryYieldPerMinuteFactor).round());
  }

  bool _isInBounds(LatLng p, LatLngBounds b) {
    final south = min(b.southwest.latitude, b.northeast.latitude);
    final north = max(b.southwest.latitude, b.northeast.latitude);
    final west = min(b.southwest.longitude, b.northeast.longitude);
    final east = max(b.southwest.longitude, b.northeast.longitude);
    return p.latitude >= south &&
        p.latitude <= north &&
        p.longitude >= west &&
        p.longitude <= east;
  }

  bool _isUpdatingVisibleTerritories = false;

  Future<void> _updateVisibleTerritories({bool force = false}) async {
    if (!_mapReady || !_controller.isCompleted) return;
    if (_isUpdatingVisibleTerritories && !force) return;
    _isUpdatingVisibleTerritories = true;
    try {
      final controller = await _controller.future;
      LatLngBounds bounds;
      try {
        bounds = await controller.getVisibleRegion();
      } catch (_) {
        return;
      }
      final keysInBounds = <String>[];
      _territoryClaims.forEach((key, claim) {
        final center = _tileCenterFromKey(key);
        if (_isInBounds(center, bounds)) keysInBounds.add(key);
      });

      if (keysInBounds.isEmpty) {
        if (!mounted) return;
        setState(() {
          _visibleTerritoryTiles.clear();
          _visibleTerritoryLabels.clear();
          _visibleClusterMarkers.clear();
        });
        return;
      }

      // Clusterização simples para zooms baixos
      if (_lastMapZoom < 14) {
        final Map<String, _ClusterAgg> buckets = {};
        for (final key in keysInBounds) {
          final center = _tileCenterFromKey(key);
          final latBucket =
              (center.latitude / (_territoryCellSizeDeg * 2)).floor();
          final lngBucket =
              (center.longitude / (_territoryCellSizeDeg * 2)).floor();
          final bucketKey = '${latBucket}_$lngBucket';
          final agg = buckets.putIfAbsent(bucketKey, () => _ClusterAgg());
          agg.count += 1;
          agg.latSum += center.latitude;
          agg.lngSum += center.longitude;
          final claim = _territoryClaims[key];
          if (claim != null && claim.ownerId == _currentUser?.id) {
            agg.hasMine = true;
          }
        }

        final markers = <Marker>{};
        for (final entry in buckets.entries) {
          final agg = entry.value;
          final center = LatLng(
            agg.latSum / max(1, agg.count),
            agg.lngSum / max(1, agg.count),
          );
          final icon =
              await _getClusterIcon(agg.count, isMine: agg.hasMine ?? false);
          markers.add(
            Marker(
              markerId: MarkerId('cluster_${entry.key}'),
              position: center,
              icon: icon,
              anchor: const Offset(0.5, 0.5),
              zIndex: 2,
              infoWindow: InfoWindow(
                title: '${agg.count} células',
                snippet: agg.hasMine == true ? 'Você domina aqui' : null,
              ),
            ),
          );
        }

        if (!mounted) return;
        setState(() {
          _visibleTerritoryTiles.clear();
          _visibleTerritoryLabels.clear();
          _visibleClusterMarkers
            ..clear()
            ..addAll(markers);
        });
        return;
      }

      final polys = <Polygon>{};
      final labels = <Marker>{};
      for (final key in keysInBounds) {
        final poly = _territoryTilePolygons[key];
        if (poly != null) polys.add(poly);
        final claim = _territoryClaims[key];
        if (claim == null) continue;
        final perMinute = _tileYieldPerMinute(key);
        final center = _tileCenterFromKey(key);
        final icon = await _getTileLabelIcon(
          perMinute,
          isMine: claim.ownerId == _currentUser?.id,
        );
        labels.add(
          Marker(
            markerId: MarkerId('tile_label_$key'),
            position: center,
            icon: icon,
            anchor: const Offset(0.5, 0.5),
            zIndex: 3,
            consumeTapEvents: false,
          ),
        );
      }

      if (!mounted) return;
      setState(() {
        _visibleClusterMarkers.clear();
        _visibleTerritoryTiles
          ..clear()
          ..addAll(polys);
        _visibleTerritoryLabels
          ..clear()
          ..addAll(labels);
      });
    } finally {
      _isUpdatingVisibleTerritories = false;
    }
  }

  Future<BitmapDescriptor> _getTileLabelIcon(int perMinute,
      {required bool isMine}) async {
    final cacheKey = 'pm_${perMinute}_${isMine ? 1 : 0}';
    if (_labelIconCache.containsKey(cacheKey)) {
      return _labelIconCache[cacheKey]!;
    }
    final bg = isMine ? AppColors.primaryOrange : Colors.red.shade700;
    final fg = Colors.white;
    final descriptor =
        await _buildTextIcon(text: '+$perMinute pts/min', bg: bg, fg: fg);
    _labelIconCache[cacheKey] = descriptor;
    return descriptor;
  }

  Future<BitmapDescriptor> _getClusterIcon(int count,
      {required bool isMine}) async {
    final cacheKey = 'cl_${count}_${isMine ? 1 : 0}';
    if (_labelIconCache.containsKey(cacheKey)) {
      return _labelIconCache[cacheKey]!;
    }
    final bg = isMine ? AppColors.primaryOrange : Colors.red.shade700;
    final fg = Colors.white;
    final descriptor = await _buildTextIcon(
      text: '${count}x',
      bg: bg,
      fg: fg,
    );
    _labelIconCache[cacheKey] = descriptor;
    return descriptor;
  }

  Future<BitmapDescriptor> _buildTextIcon({
    required String text,
    required Color bg,
    required Color fg,
    double width = 140,
    double height = 64,
  }) async {
    final recorder = ui.PictureRecorder();
    final canvas = Canvas(recorder);
    final rect = Rect.fromLTWH(0, 0, width, height);
    final rrect = RRect.fromRectAndRadius(rect, const Radius.circular(14));
    final paint = Paint()..color = bg;
    canvas.drawRRect(rrect, paint);

    final tp = TextPainter(
      text: TextSpan(
        text: text,
        style: TextStyle(
          color: fg,
          fontSize: 20,
          fontWeight: FontWeight.bold,
        ),
      ),
      textDirection: TextDirection.ltr,
      maxLines: 1,
    )..layout(maxWidth: width - 16);

    tp.paint(
      canvas,
      Offset((width - tp.width) / 2, (height - tp.height) / 2),
    );

    final picture = recorder.endRecording();
    final img = await picture.toImage(width.toInt(), height.toInt());
    final byteData = await img.toByteData(format: ui.ImageByteFormat.png);
    final bytes = byteData!.buffer.asUint8List();
    return BitmapDescriptor.fromBytes(bytes);
  }

  int _countOwnedNeighbors(String key, String ownerId) {
    final parts = key.split('_');
    if (parts.length != 2) return 0;
    final latBucket = int.tryParse(parts[0]) ?? 0;
    final lngBucket = int.tryParse(parts[1]) ?? 0;
    int count = 0;
    for (int dLat = -1; dLat <= 1; dLat++) {
      for (int dLng = -1; dLng <= 1; dLng++) {
        if (dLat == 0 && dLng == 0) continue;
        final nbKey = '${latBucket + dLat}_${lngBucket + dLng}';
        final claim = _territoryClaims[nbKey];
        if (claim != null && claim.ownerId == ownerId) count++;
      }
    }
    return count;
  }

  double _adjacencyMultiplier(int neighbors) {
    final mult = 1 + neighbors * _territoryAdjacencyStep;
    return min(_territoryAdjacencyCap, mult);
  }

  bool _isPointInsidePolygon(LatLng point, List<LatLng> polygon) {
    bool inside = false;
    for (int i = 0, j = polygon.length - 1; i < polygon.length; j = i++) {
      final double xi = polygon[i].longitude;
      final double yi = polygon[i].latitude;
      final double xj = polygon[j].longitude;
      final double yj = polygon[j].latitude;
      final bool intersect = ((yi > point.latitude) != (yj > point.latitude)) &&
          (point.longitude <
              (xj - xi) *
                      (point.latitude - yi) /
                      ((yj - yi) == 0 ? 1e-9 : (yj - yi)) +
                  xi);
      if (intersect) inside = !inside;
    }
    return inside;
  }

  List<LatLng> _clipPolygon(List<LatLng> subject, List<LatLng> clip) {
    if (subject.length < 3 || clip.length < 3) return <LatLng>[];
    List<LatLng> output = List.from(subject);
    for (int i = 0; i < clip.length; i++) {
      final LatLng a = clip[i];
      final LatLng b = clip[(i + 1) % clip.length];
      final input = List<LatLng>.from(output);
      output = [];
      if (input.isEmpty) break;
      LatLng prev = input.last;
      for (final curr in input) {
        final currInside = _isLeft(a, b, curr) <= 0;
        final prevInside = _isLeft(a, b, prev) <= 0;
        if (currInside) {
          if (!prevInside) {
            output.add(_intersection(prev, curr, a, b));
          }
          output.add(curr);
        } else if (prevInside) {
          output.add(_intersection(prev, curr, a, b));
        }
        prev = curr;
      }
    }
    return output;
  }

  void _handlePolygonTakeover(PolygonId newId, List<LatLng> newPoly) {
    if (_currentUser?.id == null) return;
    final toRemove = <PolygonId>[];
    final contested = <Polygon>[];
    for (final poly in _polygons) {
      if (poly.polygonId == newId) continue;
      final owner = _polygonOwnerIds[poly.polygonId];
      if (owner == _currentUser!.id) continue;
      final overlap = _clipPolygon(poly.points, newPoly);
      if (overlap.length >= 3) {
        toRemove.add(poly.polygonId);
        contested.add(
          _buildStyledPolygon(
            id: 'contested_${poly.polygonId.value}_${newId.value}',
            points: overlap,
            isMine: true,
            zIndex: 12,
          ),
        );
      }
    }
    if (toRemove.isNotEmpty) {
      double takeoverArea = 0;
      for (final c in contested) {
        takeoverArea += _computeAreaM2(c.points);
      }
      final takeoverPoints =
          (takeoverArea * _perSquareMeterPoints).round() +
              (_territoryTakeoverBonus * toRemove.length);
      _territoryCapturePoints += takeoverPoints;
      _takeoverCountThisRun += toRemove.length;
      _removePolygonsById(toRemove);
      _contestedOverlays
        ..removeWhere((p) => p.polygonId.value.startsWith('contested_'))
        ..addAll(contested);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              'Você conquistou ${toRemove.length} áreas (+$takeoverPoints pts).',
            ),
          ),
        );
      }
    }
  }

  Polygon _buildStyledPolygon({
    required String id,
    required List<LatLng> points,
    required bool isMine,
    int zIndex = 5,
  }) {
    return Polygon(
      polygonId: PolygonId(id),
      points: points,
      fillColor:
          (isMine ? Colors.green : Colors.red).withOpacity(isMine ? 0.22 : 0.18),
      strokeColor: isMine ? Colors.green.shade700 : Colors.red.shade700,
      strokeWidth: isMine ? 4 : 3,
      zIndex: zIndex,
    );
  }

  List<LatLng> _simplifyPolygon(List<LatLng> pts, {double tolerance = 0.00005}) {
    if (pts.length < 5) return pts;
    final result = <LatLng>[];
    _dpSimplify(pts, 0, pts.length - 1, tolerance * tolerance, result);
    if (result.isEmpty) return pts;
    result.insert(0, pts.first);
    result.add(pts.last);
    return result;
  }

  void _dpSimplify(
    List<LatLng> pts,
    int start,
    int end,
    double tol2,
    List<LatLng> out,
  ) {
    if (end <= start + 1) return;
    double maxDist = 0;
    int idx = 0;
    final a = pts[start];
    final b = pts[end];
    for (int i = start + 1; i < end; i++) {
      final d = _perpendicularDistance2(pts[i], a, b);
      if (d > maxDist) {
        idx = i;
        maxDist = d;
      }
    }
    if (maxDist > tol2) {
      _dpSimplify(pts, start, idx, tol2, out);
      out.add(pts[idx]);
      _dpSimplify(pts, idx, end, tol2, out);
    }
  }

  double _perpendicularDistance2(LatLng p, LatLng a, LatLng b) {
    final x0 = p.latitude;
    final y0 = p.longitude;
    final x1 = a.latitude;
    final y1 = a.longitude;
    final x2 = b.latitude;
    final y2 = b.longitude;
    final dx = x2 - x1;
    final dy = y2 - y1;
    if (dx == 0 && dy == 0) {
      final dx0 = x0 - x1;
      final dy0 = y0 - y1;
      return dx0 * dx0 + dy0 * dy0;
    }
    final t = ((x0 - x1) * dx + (y0 - y1) * dy) / (dx * dx + dy * dy);
    final projX = x1 + t * dx;
    final projY = y1 + t * dy;
    final ddx = x0 - projX;
    final ddy = y0 - projY;
    return ddx * ddx + ddy * ddy;
  }

  void _removePolygonsById(List<PolygonId> ids) {
    if (ids.isEmpty) return;
    _polygons.removeWhere((p) => ids.contains(p.polygonId));
    for (final id in ids) {
      final markerId = _polygonMarkers[id];
      if (markerId != null) {
        _markers.removeWhere((m) => m.markerId == markerId);
        _polygonMarkers.remove(id);
      }
      _polygonAreas.remove(id);
      _polygonOwnerIds.remove(id);
    }
    if (mounted) setState(() {});
  }

  void _flashCapturedTile(String key) {
    final base = _territoryTilePolygons[key];
    if (base == null) return;
    final flash = Polygon(
      polygonId:
          PolygonId('flash_${key}_${DateTime.now().millisecondsSinceEpoch}'),
      points: base.points,
      fillColor: AppColors.primaryOrange.withOpacity(0.55),
      strokeColor: base.strokeColor,
      strokeWidth: base.strokeWidth + 1,
      zIndex: 5,
    );
    setState(() {
      _captureFlashOverlays.add(flash);
    });
    Future.delayed(const Duration(milliseconds: 950), () {
      if (!mounted) return;
      setState(() {
        _captureFlashOverlays.remove(flash);
      });
    });
  }

  Future<void> _processPassiveYield() async {
    if (_currentUser?.id == null || _territoryClaims.isEmpty) return;
    final now = DateTime.now();
    int earned = 0;
    _territoryClaims.updateAll((key, claim) {
      if (claim.ownerId != _currentUser!.id) return claim;
      final minutes = now.difference(claim.lastRewardAt).inMinutes;
      if (minutes <= 0) return claim;
      final center = _tileCenterFromKey(key);
      final basePoints =
          max(5, (_tileAreaM2(center.latitude) * _perSquareMeterPoints).round());
      final perMinute =
          max(1, (basePoints * _territoryYieldPerMinuteFactor).round());
      earned += perMinute * minutes;
      return claim.copyWith(lastRewardAt: now);
    });
    if (earned > 0) {
      _territoryBankPoints += earned;
    }
    await _saveTerritoryState();
    if (earned > 0 && mounted) {
      setState(() {});
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              'Você resgatou +$earned pts dos territórios ativos.',
            ),
          ),
        );
      });
    }
  }

  Future<void> _showAdminWipeDialog() async {
    if (_isWipingAdmin) return;
    final controller = TextEditingController();
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('APAGAR TODOS OS DADOS'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text(
              'Isto vai remover TODAS as corridas e territórios locais e no servidor. '
              'Digite "APAGAR TUDO" para confirmar.',
            ),
            const SizedBox(height: 12),
            TextField(
              controller: controller,
              decoration: const InputDecoration(
                labelText: 'Confirmação',
                hintText: 'APAGAR TUDO',
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Cancelar'),
          ),
          TextButton(
            onPressed: () =>
                Navigator.of(ctx).pop(controller.text.trim() == 'APAGAR TUDO'),
            child: const Text(
              'APAGAR',
              style: TextStyle(color: AppColors.accentRed),
            ),
          ),
        ],
      ),
    );
    if (confirmed == true) {
      await _wipeAllDataAdmin();
    }
  }

  Future<void> _wipeAllDataAdmin() async {
    if (_isWipingAdmin) return;
    setState(() => _isWipingAdmin = true);
    try {
      await _runRepository.deleteAllRunsAndAreas();
      try {
        await _firebaseRunRepository.deleteAllRunsAdmin();
      } catch (e) {
        // ignore: avoid_print
        print('[Admin] Falha ao apagar no Firestore: $e');
      }
      _territoryClaims.clear();
      _territoryTilePolygons.clear();
      _visibleTerritoryTiles.clear();
      _visibleClusterMarkers.clear();
      _visibleTerritoryLabels.clear();
      _captureFlashOverlays.clear();
      _polygonAreas.clear();
      _polygonOwnerIds.clear();
      _polygonMarkers.clear();
      _polygons.clear();
      _markers.clear();
      _pathPoints.clear();
      _polylines.clear();
      _conqueredPolygons.clear();
      _currentRunPolygonIds.clear();
      _capturedTileKeysThisRun.clear();
      _territoryCapturePoints = 0;
      _territoryBankPoints = 0;
      await _saveTerritoryState();
      if (mounted) {
        setState(() {});
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Todas as corridas e territórios foram apagados.'),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _isWipingAdmin = false);
    }
  }

  void _rebuildTerritoryPolygons() {
    _territoryTilePolygons.clear();
    _territoryClaims.forEach((key, claim) {
      final center = _tileCenterFromKey(key);
      final half = _territoryCellSizeDeg / 2;
      final isMine = claim.ownerId == _currentUser?.id;
      final fill = (isMine ? AppColors.primaryOrange : Colors.red)
          .withOpacity(isMine ? 0.3 : 0.18);
      final stroke = isMine ? AppColors.primaryOrange : Colors.red.shade700;
      _territoryTilePolygons[key] = Polygon(
        polygonId: PolygonId('tile_$key'),
        points: [
          LatLng(center.latitude - half, center.longitude - half),
          LatLng(center.latitude - half, center.longitude + half),
          LatLng(center.latitude + half, center.longitude + half),
          LatLng(center.latitude + half, center.longitude - half),
        ],
        fillColor: fill,
        strokeColor: stroke,
        strokeWidth: isMine ? 3 : 2,
        zIndex: 0,
      );
    });
    // Atualiza visibilidade conforme viewport
    unawaited(_updateVisibleTerritories(force: true));
  }

  Future<void> _saveTerritoryState() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final encoded = _territoryClaims.map(
        (key, value) => MapEntry(key, value.toJson()),
      );
      await prefs.setString(_territoryPrefsKey, jsonEncode(encoded));
      await prefs.setInt(_territoryBankKey, _territoryBankPoints);
    } catch (_) {}
  }

  Future<void> _flushTerritoryBank() async {
    _territoryBankPoints = 0;
    await _saveTerritoryState();
    if (mounted) setState(() {});
  }

  Future<void> _loadPersistedConqueredAreas() async {
    try {
      final areas = await _runRepository.getAllConqueredAreas();
      if (!mounted) return;
      setState(() {
        for (final area in areas) {
          final pts = area.points
              .map((e) => LatLng(e['lat'] ?? 0.0, e['lng'] ?? 0.0))
              .toList();
          if (pts.length >= 3) {
            final isMine = area.userId == _currentUser?.id;
            final polygon = _buildStyledPolygon(
              id: 'persisted_${_polygons.length + 1}',
              points: pts,
              isMine: isMine,
              zIndex: isMine ? 6 : 4,
            );
            _polygons.add(polygon);
            _polygonAreas[polygon.polygonId] = area.areaM2;
            _polygonOwnerIds[polygon.polygonId] = area.userId;
            _addAreaMarkerForPolygon(
              polygon.polygonId,
              pts,
              ownerId: area.userId,
            );
          }
        }
      });
    } catch (_) {
      // silencia erros de leitura
    }
  }

  Future<String?> _captureMapScreenshot() async {
    try {
      final controller = await _controller.future;
      final Uint8List? pngBytes = await controller.takeSnapshot();
      if (pngBytes == null) return null;
      final dir = await getApplicationDocumentsDirectory();
      final runsDir = Directory(p.join(dir.path, 'runs'));
      if (!await runsDir.exists()) {
        await runsDir.create(recursive: true);
      }
      final filename = 'run_${DateTime.now().millisecondsSinceEpoch}.png';
      final file = File(p.join(runsDir.path, filename));
      await file.writeAsBytes(pngBytes);
      return file.path;
    } catch (_) {
      return null;
    }
  }

  Future<void> _finalizeAndPersistRun() async {
    try {
      final endTime = DateTime.now();
      final durationSeconds = _duration.inSeconds;
      final distanceMeters = _distanceInMeters;
      const double kMinDistanceToSaveMeters =
          100.0; // ajuste conforme necessário
      if (distanceMeters < kMinDistanceToSaveMeters) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(
                'Distância mínima de ${kMinDistanceToSaveMeters.toStringAsFixed(0)} m para salvar. Corrida descartada.',
              ),
            ),
          );
          setState(() {
            _runState = RunState.notStarted;
            _duration = Duration.zero;
            _distanceInMeters = 0.0;
            _speedInMps = 0.0;
            _lastPosition = null;
            _pathPoints.clear();
            _polylines.clear();
            _polygons.removeWhere(
              (p) => _currentRunPolygonIds.contains(p.polygonId),
            );
            _currentRunPolygonIds.clear();
            _conqueredPolygons.clear();
          });
        }
        return;
      }
      final avgSpeedKmh = durationSeconds > 0
          ? (distanceMeters / durationSeconds) * 3.6
          : 0.0;
      final screenshotPath = await _captureMapScreenshot();

      // Gamificação: pontos por distância/área + domínio de território
      double totalArea = 0.0;
      for (final poly in _conqueredPolygons) {
        totalArea += _computeAreaM2(poly);
      }
      final int basePoints =
          ((distanceMeters * _perMeterPoints) +
                  (totalArea * _perSquareMeterPoints))
              .round();
      final int territoryPoints =
          _territoryCapturePoints + _territoryBankPoints;
      final int pointsEarned = basePoints + territoryPoints;

      final prefs = await SharedPreferences.getInstance();
      final currentUserId = prefs.getString('current_user_uid');

      final run = RunModel(
        startTime: endTime.subtract(_duration),
        endTime: endTime,
        durationSeconds: durationSeconds,
        distanceMeters: distanceMeters,
        averageSpeedKmh: avgSpeedKmh,
        screenshotPath: screenshotPath,
        points: pointsEarned,
        userId: currentUserId,
      );

      final points = <RunPointModel>[];
      for (int i = 0; i < _pathPoints.length; i++) {
        final pLatLng = _pathPoints[i];
        points.add(
          RunPointModel(
            timestamp: endTime,
            latitude: pLatLng.latitude,
            longitude: pLatLng.longitude,
            speedMps: _speedInMps,
            sequence: i,
          ),
        );
      }

      final areas = <ConqueredAreaModel>[];
      for (final poly in _conqueredPolygons) {
        final areaM2 = _computeAreaM2(poly);
        areas.add(
          ConqueredAreaModel(
            points: poly
                .map((e) => {'lat': e.latitude, 'lng': e.longitude})
                .toList(),
            areaM2: areaM2,
            userId: currentUserId,
          ),
        );
      }

      await _runRepository.insertRunWithDetails(
        run: run,
        points: points,
        areas: areas,
      );
      if (currentUserId != null) {
        try {
          await _firebaseRunRepository.createRunWithDetails(
            run: run,
            points: points,
            areas: areas,
          );
          // ignore: avoid_print
          print('[RunPage] Run synced to Firestore for uid=$currentUserId');
        } catch (e) {
          // ignore: avoid_print
          print('[RunPage] Failed to sync run to Firestore: $e');
        }
      }
      // Atualiza o progresso das metas com base nesta corrida
      try {
        await GoalRepository.instance.applyRunProgress(
          distanceMeters: distanceMeters,
          durationSeconds: durationSeconds,
        );
      } catch (_) {}

      await _flushTerritoryBank();

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              'Corrida salva! +$pointsEarned pts (distância/área + território $territoryPoints).',
            ),
          ),
        );
        // Resetar a UI para o estado inicial (sem estatísticas e sem botões de parar/pausar)
        setState(() {
          _runState = RunState.notStarted;
          _duration = Duration.zero;
          _distanceInMeters = 0.0;
          _speedInMps = 0.0;
          _lastPosition = null;
          _pathPoints.clear();
          _polylines.clear();
          _conqueredPolygons.clear();
          _currentRunPolygonIds.clear();
          _capturedTileKeysThisRun.clear();
          _territoryCapturePoints = 0;
          _takeoverCountThisRun = 0;
          // Mantém os polígonos conquistados na tela
        });
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('Falha ao salvar corrida: $e')));
      }
    }
  }

  // Formata a duração para o formato HH:MM:SS.
  String _formatDuration(Duration duration) {
    String twoDigits(int n) => n.toString().padLeft(2, '0');
    String twoDigitMinutes = twoDigits(duration.inMinutes.remainder(60));
    String twoDigitSeconds = twoDigits(duration.inSeconds.remainder(60));
    return "${twoDigits(duration.inHours)}:$twoDigitMinutes:$twoDigitSeconds";
  }

  // Formata a distância de metros para quilômetros com duas casas decimais.
  String _formatDistance(double distance) =>
      (distance / 1000).toStringAsFixed(2);
  // Formata a velocidade de m/s para km/h com uma casa decimal.
  String _formatSpeed(double speed) => (speed * 3.6).toStringAsFixed(1);

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: _isDarkMode
          ? const Color(0xff242f3e)
          : AppColors.lightBackground,
      appBar: AppBar(
        title: GestureDetector(
          onLongPress: _showAdminWipeDialog,
          child: Text(
            'Corrida',
            style: TextStyle(
              color: _isDarkMode ? Colors.white : AppColors.darkBlue,
            ),
          ),
        ),
        backgroundColor: _isDarkMode
            ? const Color(0xff242f3e)
            : AppColors.lightBackground,
        elevation: 0,
        iconTheme: IconThemeData(
          color: _isDarkMode ? Colors.white : AppColors.darkBlue,
        ),
      ),
      body: Stack(
        children: [
          // Exibe um indicador de progresso enquanto a posição inicial é carregada.
          _initialCameraPosition == null
              ? const Center(
                  child: CircularProgressIndicator(
                    valueColor: AlwaysStoppedAnimation<Color>(
                      AppColors.primaryOrange,
                    ),
                  ),
                )
              : GoogleMap(
                  initialCameraPosition: _initialCameraPosition!,
                  myLocationEnabled: true,
                  myLocationButtonEnabled: false,
                  zoomControlsEnabled: false,
                  polylines: _polylines,
                  // Somente polígonos da rota e marcadores
                  polygons: _polygons,
                  markers: _markers,
                  onMapCreated: (GoogleMapController controller) {
                    _controller.complete(controller);
                    _mapReady = true;
                    _lastMapZoom =
                        _initialCameraPosition?.zoom ?? _lastMapZoom;
                    // Define o estilo do mapa após sua criação.
                    controller.setMapStyle(_isDarkMode ? _darkMapStyle : null);
                    _updateVisibleTerritories(force: true);
                  },
                ),
          // IA: overlay durante verificação de clima/recomendação
          if (_isLoadingRecommendation)
            Container(
              color: Colors.black.withOpacity(0.5),
              child: const Center(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    CircularProgressIndicator(
                      valueColor: AlwaysStoppedAnimation<Color>(
                        AppColors.primaryOrange,
                      ),
                    ),
                    SizedBox(height: 16),
                    Text(
                      'Verificando o clima...',
                      style: TextStyle(color: Colors.white, fontSize: 16),
                    ),
                  ],
                ),
              ),
            ),
          Positioned(
            top: 0,
            right: 16,
            child: Column(
              children: [
                // Botão para alternar o tema do mapa.
                FloatingActionButton(
                  heroTag: 'theme_btn',
                  onPressed: _toggleMapTheme,
                  backgroundColor: AppColors.white,
                  mini: true,
                  child: Icon(
                    _isDarkMode ? Icons.wb_sunny : Icons.nightlight_round,
                    color: AppColors.darkBlue,
                  ),
                ),
                const SizedBox(height: 8),
                // Botão para centralizar o mapa na localização atual do usuário.
                FloatingActionButton(
                  heroTag: 'location_btn',
                  onPressed: () async {
                    final position = await Geolocator.getCurrentPosition();
                    _updateCameraPosition(position);
                  },
                  backgroundColor: AppColors.white,
                  mini: true,
                  child: const Icon(
                    Icons.my_location,
                    color: AppColors.darkBlue,
                  ),
                ),
              ],
            ),
          ),
          Align(alignment: Alignment.bottomCenter, child: _buildControlPanel()),
        ],
      ),
    );
  }

  // Constrói o painel de controle inferior com estatísticas e botões de ação.
  Widget _buildControlPanel() {
    return Container(
      padding: const EdgeInsets.fromLTRB(24.0, 0, 24.0, 32.0),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          // Anima a aparição do painel de estatísticas.
          AnimatedSwitcher(
            duration: const Duration(milliseconds: 400),
            transitionBuilder: (child, animation) {
              return SlideTransition(
                position: Tween<Offset>(
                  begin: const Offset(0, 1),
                  end: Offset.zero,
                ).animate(animation),
                child: FadeTransition(opacity: animation, child: child),
              );
            },
            // Mostra o painel apenas se a corrida foi iniciada.
            child: _runState != RunState.notStarted
                ? _ExpandableStatsPanel(
                    key: const ValueKey('stats_panel'),
                    runState: _runState,
                    durationText: _formatDuration(_duration),
                    distanceText: _formatDistance(_distanceInMeters),
                    speedText: _formatSpeed(_speedInMps),
                  )
                : const SizedBox(key: ValueKey('empty_box')),
          ),
          const SizedBox(height: 8),
          if (_currentUser != null)
            _TerritorySummaryCard(
              capturedCount: _takeoverCountThisRun,
              capturePoints: _territoryCapturePoints,
              passiveBankPoints: 0,
              adjacencyStep: _territoryAdjacencyStep,
              adjacencyCap: _territoryAdjacencyCap,
              yieldPerMinuteFactor: _territoryYieldPerMinuteFactor,
              isExpanded: _territoryExpanded,
              onToggle: () =>
                  setState(() => _territoryExpanded = !_territoryExpanded),
            ),
          const SizedBox(height: 12),
          _buildActionButtons(),
        ],
      ),
    );
  }

  // Constrói os botões de ação (iniciar, pausar, parar).
  Widget _buildActionButtons() {
    return AnimatedSwitcher(
      duration: const Duration(milliseconds: 300),
      transitionBuilder: (child, animation) =>
          ScaleTransition(scale: animation, child: child),
      // Alterna entre o botão de 'iniciar' e os botões de 'pausar'/'parar'.
      child: _runState == RunState.notStarted
          ? SizedBox(
              key: const ValueKey('start_button'),
              height: 80,
              width: 80,
              child: FloatingActionButton(
                heroTag: 'start_btn',
                onPressed: _isLoadingRecommendation
                    ? null
                    : _getWeatherRecommendationAndStartRun,
                backgroundColor: AppColors.primaryOrange,
                child: _isLoadingRecommendation
                    ? const CircularProgressIndicator(color: Colors.white)
                    : const Icon(
                        Icons.play_arrow,
                        color: Colors.white,
                        size: 50,
                      ),
              ),
            )
          : Row(
              key: const ValueKey('run_buttons'),
              mainAxisAlignment: MainAxisAlignment.spaceEvenly,
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                FloatingActionButton(
                  heroTag: 'stop_btn',
                  onPressed: _stopRun,
                  backgroundColor: AppColors.accentRed,
                  child: const Icon(Icons.stop, color: Colors.white),
                ),
                SizedBox(
                  height: 80,
                  width: 80,
                  child: FloatingActionButton(
                    heroTag: 'pause_resume_btn',
                    onPressed: _runState == RunState.running
                        ? _pauseTracking
                        : _startOrResumeTracking,
                    backgroundColor: AppColors.primaryOrange,
                    child: AnimatedSwitcher(
                      duration: const Duration(milliseconds: 300),
                      transitionBuilder: (child, animation) =>
                          ScaleTransition(scale: animation, child: child),
                      child: Icon(
                        _runState == RunState.running
                            ? Icons.pause
                            : Icons.play_arrow,
                        key: ValueKey<RunState>(_runState),
                        color: Colors.white,
                        size: 50,
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 56),
              ],
            ),
    );
  }

  // IA: fluxo de recomendação antes de iniciar a corrida
Future<void> _getWeatherRecommendationAndStartRun() async {
  if (_isLoadingRecommendation) return;
  setState(() => _isLoadingRecommendation = true);
  try {
    final pos = await _determinePosition();
    // 1. OBTÉM DADOS DO CLIMA
    final OneCallWeatherModel weather = await _weatherService
        .getWeather(pos.latitude, pos.longitude)
        .timeout(const Duration(seconds: 15));

    // 2. OBTÉM A RECOMENDAÇÃO ESTRUTURADA
    final RecommendationData recommendationData =
        _recommendationService.getRecommendation(weather);

    if (!mounted) return;
    setState(() => _isLoadingRecommendation = false);

    // 3. PASSA O OBJETO ESTRUTURADO (e o modelo de clima) PARA A FUNÇÃO DE DIÁLOGO
    await _showRecommendationDialog(recommendationData, weather);
  } catch (e) {
    if (!mounted) return;
    setState(() => _isLoadingRecommendation = false);
    _showErrorAndAskToStart(e.toString());
  }
}

//Retorna Icone do clima principal
IconData getWeatherIcon(int weatherId, bool isDayTime) {
  // --- GRUPO 2xx: Tempestade ---
  if (weatherId >= 200 && weatherId < 300) {
    return CupertinoIcons.cloud_bolt_rain;
  } 

  // --- GRUPO 3xx, 5xx: Chuva ---
  if (weatherId >= 300 && weatherId < 600) {
    if (weatherId >= 502 && weatherId <= 531) {
       // Chuva forte/aguaceiro
       return CupertinoIcons.cloud_heavyrain;
    }
    // Chuva leve/moderada
    return CupertinoIcons.cloud_drizzle; 
  }

  // --- GRUPO 6xx: Neve (Caso aconteça) ---
  if (weatherId >= 600 && weatherId < 700) {
    return CupertinoIcons.snow;
  }

  // --- GRUPO 7xx: Atmosfera (Névoa, Neblina) ---
  if (weatherId >= 700 && weatherId < 800) {
    return CupertinoIcons.cloud_fog;
  }
  
  // --- GRUPO 8xx: Nuvens e Céu Limpo ---
  if (weatherId == 800) {
    // 800: Céu limpo
    return isDayTime ? CupertinoIcons.sun_max : CupertinoIcons.moon;
  }
  if (weatherId >= 801 && weatherId <= 802) {
    // 801-802: Nuvens dispersas/poucas nuvens
    return isDayTime ? CupertinoIcons.cloud_sun : CupertinoIcons.cloud_moon;
  }
  if (weatherId >= 803 && weatherId <= 804) {
    // 803-804: Nublado
    return CupertinoIcons.cloud;
  }

  return CupertinoIcons.thermometer; 
}


  Future<void> _showRecommendationDialog(RecommendationData recommendationData, OneCallWeatherModel weather) async {
  
  // Extração de dados
  final String temp = weather.current.feels_like.toStringAsFixed(0);
  final String humidity = weather.current.humidity.toString();
  final int weatherId = weather.current.weatherId;
  final bool isDay = weather.current.isDayTime;

  final double screenWidth = MediaQuery.of(context).size.width;

  await showDialog<void>(
    context: context,
    barrierDismissible: false,
    builder: (_) => Dialog(
      backgroundColor: Colors.transparent, 
      child: Container(
        width: screenWidth * 0.8,
        padding: const EdgeInsets.all(24.0),
        decoration: BoxDecoration(
          color: AppColors.cardBackground, // Fundo Quase Preto/Dark Blue
          borderRadius: BorderRadius.circular(16.0),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withOpacity(0.5),
              blurRadius: 10,
              offset: const Offset(0, 5),
            ),
          ],
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            // --- 1. CABEÇALHO ---
            const Text(
              'Pronto para a Correr?',
              textAlign: TextAlign.left,
              style: TextStyle(
                color: AppColors.primaryOrange,
                fontSize: 20,
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 8),
            Container(height: 2, color: AppColors.primaryOrange.withOpacity(0.7)),
            const SizedBox(height: 24),
            
            // --- 2. INFORMAÇÕES DO CLIMA ATUAL (Corpo Principal) ---
            Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: <Widget>[
                // Ícone Grande
                Icon(
                  getWeatherIcon(weatherId, isDay), // Ícone dinâmico
                  size: 60,
                  color: AppColors.idealIconColor,
                ),
                const SizedBox(width: 20),
                // Temperatura e Umidade
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      '$temp°C', // Temperatura (Ex: 28°C)
                      style: const TextStyle(
                        color: AppColors.textColor,
                        fontSize: 48,
                        fontWeight: FontWeight.w900,
                        height: 1.0, 
                      ),
                    ),
                    Text(
                      '$humidity% Umidade', // Umidade (Ex: 46% Umidade)
                      style: TextStyle(
                        color: AppColors.textColor.withOpacity(0.7),
                        fontSize: 14,
                      ),
                    ),
                  ],
                ),
              ],
            ),
            const SizedBox(height: 20),

            // --- MENSAGEM PRINCIPAL LIMPA (Do objeto de dados) ---
            Text(
              // Remove emojis e dados numéricos duplicados para a mensagem de status
              recommendationData.mainTip
                  .replaceAll(RegExp(r'[😊🥵🥶🔥💨⛈️🌧️🌦️🌫️☁️]'), '') 
                  .replaceAll(RegExp(r'\s*\(Sensação:.*'), '')
                  .trim(),
              style: const TextStyle(
                color: AppColors.textColor,
                fontSize: 16,
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 10), // Espaço após a mainTip
            
            // --EXIBIÇÃO DAS DICAS SECUNDÁRIAS
            ...recommendationData.secondaryTips.map((tip) {
                return Padding(
                    padding: const EdgeInsets.only(bottom: 4.0),
                    child: Text(
                        tip, 
                        style: TextStyle(
                            color: AppColors.textColor.withOpacity(0.9),
                            fontSize: 14,
                            // Use um estilo diferente, se quiser dar mais destaque
                        ),
                    ),
                );
            }).toList(),
            // -- EXIBIÇÃO DAS DICAS SECUNDÁRIAS
            const SizedBox(height: 20),
            
            // --- 3. PREVISÃO PARA PRÓXIMAS HORAS ---
            const Divider(color: AppColors.primaryOrange, thickness: 1), 
            const SizedBox(height: 10),

            const Text(
              '→ Previsão (Próximas Horas)',
              style: TextStyle(
                color: AppColors.primaryOrange,
                fontSize: 14,
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 8),

            // Lista de Alertas/Estabilidade
            ...recommendationData.predictionTips.map((tip) {
                return Padding(
                    padding: const EdgeInsets.only(bottom: 4.0),
                    child: Text(
                        
                        tip, 
                        style: TextStyle(
                            color: AppColors.textColor.withOpacity(0.9),
                            fontSize: 14,
                        ),
                    ),
                );
            }).toList(),
            const SizedBox(height: 24),

            // --- 4. BOTÃO DE AÇÃO ---
            ElevatedButton(
              onPressed: () {
                Navigator.of(context).pop();
                _startOrResumeTracking(); // Sua função original
              },
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.primaryOrange, 
                padding: const EdgeInsets.symmetric(vertical: 14),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(10),
                ),
              ),
              child: const Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Text(
                    'OK, VAMOS LÁ!',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  SizedBox(width: 8),
                  Icon(Icons.rocket_launch, color: Colors.white, size: 20),
                ],
              ),
            ),
          ],
        ),
      ),
    ),
  );
}
  void _showErrorAndAskToStart(String errorMsg) {
    showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (BuildContext context) {
        return AlertDialog(
          title: const Text('Erro ao buscar clima'),
          content: SingleChildScrollView(
            child: Text(
              'Não foi possível obter a recomendação climática:\n\n$errorMsg\n\nDeseja iniciar a corrida mesmo assim?',
            ),
          ),
          actions: <Widget>[
            TextButton(
              child: const Text('Cancelar'),
              onPressed: () {
                Navigator.of(context).pop();
              },
            ),
            TextButton(
              child: const Text('Iniciar corrida'),
              onPressed: () {
                Navigator.of(context).pop();
                _startOrResumeTracking();
              },
            ),
          ],
        );
      },
    );
  }

  // Calcula o centróide de um polígono
  LatLng _centroid(List<LatLng> pts) {
    double x = 0, y = 0, z = 0;
    for (final p in pts) {
      final lat = p.latitude * pi / 180;
      final lon = p.longitude * pi / 180;
      x += cos(lat) * cos(lon);
      y += cos(lat) * sin(lon);
      z += sin(lat);
    }
    final total = pts.length.toDouble();
    x /= total;
    y /= total;
    z /= total;
    final lon = atan2(y, x);
    final hyp = sqrt(x * x + y * y);
    final lat = atan2(z, hyp);
    return LatLng(lat * 180 / pi, lon * 180 / pi);
  }

  LatLng? _findDeepestPoint(List<LatLng> pts) {
    if (pts.length < 3) return null;
    // Usa o centroide como ponto de partida
    final center = _centroid(pts);
    double bestDist = double.infinity;
    LatLng? best = center;
    // Amostra cada ponto e seu meio com o centroide para achar um ponto bem interno
    for (final p in pts) {
      final mid = LatLng(
        (p.latitude + center.latitude) / 2,
        (p.longitude + center.longitude) / 2,
      );
      final d = _distanceToEdge(mid, pts);
      if (d < bestDist) {
        bestDist = d;
        best = mid;
      }
    }
    return best;
  }

  double _distanceToEdge(LatLng p, List<LatLng> poly) {
    double minDist = double.infinity;
    for (int i = 0, j = poly.length - 1; i < poly.length; j = i++) {
      final a = poly[j];
      final b = poly[i];
      final dist = _pointSegmentDistance(p, a, b);
      if (dist < minDist) minDist = dist;
    }
    return minDist;
  }

  double _pointSegmentDistance(LatLng p, LatLng a, LatLng b) {
    final px = p.latitude;
    final py = p.longitude;
    final ax = a.latitude;
    final ay = a.longitude;
    final bx = b.latitude;
    final by = b.longitude;
    final dx = bx - ax;
    final dy = by - ay;
    if (dx == 0 && dy == 0) {
      final dxp = px - ax;
      final dyp = py - ay;
      return sqrt(dxp * dxp + dyp * dyp);
    }
    final t = ((px - ax) * dx + (py - ay) * dy) / (dx * dx + dy * dy);
    final tt = t.clamp(0.0, 1.0);
    final projX = ax + tt * dx;
    final projY = ay + tt * dy;
    final ddx = px - projX;
    final ddy = py - projY;
    return sqrt(ddx * ddx + ddy * ddy);
  }

  Future<BitmapDescriptor> _buildAvatarMarkerIcon(
    UserModel? user, {
    double size = 80,
  }) async {
    final recorder = ui.PictureRecorder();
    final canvas = Canvas(recorder);
    final paint = Paint()..isAntiAlias = true;
    final radius = size / 2;
    final center = Offset(radius, radius);

    // Fundo branco com borda
    paint.color = Colors.white;
    canvas.drawCircle(center, radius, paint);
    paint.color = AppColors.primaryOrange;
    canvas.drawCircle(center, radius - 4, paint);

    final avatarB64 = user?.avatarBase64;
    if (avatarB64 != null && avatarB64.isNotEmpty) {
      try {
        final bytes = base64Decode(avatarB64);
        final codec = await ui.instantiateImageCodec(
          bytes,
          targetWidth: size.toInt(),
          targetHeight: size.toInt(),
        );
        final frame = await codec.getNextFrame();
        final src =
            Offset.zero &
            Size(frame.image.width.toDouble(), frame.image.height.toDouble());
        final dst = Rect.fromCircle(center: center, radius: radius - 6);
        canvas.save();
        final clipPath = Path()..addOval(dst);
        canvas.clipPath(clipPath);
        paint.color = Colors.white;
        canvas.drawImageRect(frame.image, src, dst, paint);
        canvas.restore();
      } catch (_) {
        // Fallback para inicial
      }
    } else {
      // Letra inicial
      final initial = () {
        final n = (user?.name ?? '').trim();
        if (n.isEmpty) return '?';
        return n[0].toUpperCase();
      }();
      final tp = TextPainter(
        text: TextSpan(
          text: initial,
          style: const TextStyle(
            color: Colors.white,
            fontWeight: FontWeight.bold,
            fontSize: 28,
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      tp.paint(
        canvas,
        Offset(center.dx - tp.width / 2, center.dy - tp.height / 2),
      );
    }

    final picture = recorder.endRecording();
    final img = await picture.toImage(size.toInt(), size.toInt());
    final byteData = await img.toByteData(format: ui.ImageByteFormat.png);
    final bytes = byteData!.buffer.asUint8List();
    return BitmapDescriptor.fromBytes(bytes);
  }

  Future<void> _addAreaMarkerForPolygon(
    PolygonId pid,
    List<LatLng> pts, {
    String? ownerId,
  }) async {
    final center = _centroid(pts);
    final anchor = _findDeepestPoint(pts) ?? center;
    UserModel? owner;
    if (ownerId != null) {
      try {
        owner = await _userRepository.getUserById(ownerId);
      } catch (_) {}
    }
    owner ??= _currentUser;
    final icon = await _buildAvatarMarkerIcon(owner, size: 80);
    final markerId = MarkerId('m_${pid.value}');
    final marker = Marker(
      markerId: markerId,
      position: anchor,
      icon: icon,
      infoWindow: InfoWindow(
        title: owner?.name ?? 'Usuário',
        snippet: (owner?.location ?? '').isNotEmpty ? owner!.location! : null,
      ),
      onTap: () {
        final area = _polygonAreas[pid] ?? 0.0;
        _showUserPopup(owner, area);
      },
    );
    if (!mounted) return;
    setState(() {
      _polygonMarkers[pid] = markerId;
      _markers.add(marker);
    });
    try {
      final controller = await _controller.future;
      controller.showMarkerInfoWindow(markerId);
    } catch (_) {}
  }

  void _showUserPopup(UserModel? user, double areaM2) {
    final ptsArea = (areaM2 * _perSquareMeterPoints).round();
    showModalBottomSheet(
      context: context,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
      ),
      builder: (context) {
        return Padding(
          padding: const EdgeInsets.fromLTRB(12, 12, 12, 24),
          child: Container(
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(16),
            ),
            padding: const EdgeInsets.all(16),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    CircleAvatar(
                      backgroundColor: Colors.grey.shade200,
                      backgroundImage: (user?.avatarBase64 != null)
                          ? MemoryImage(base64Decode(user!.avatarBase64!))
                          : null,
                      child: (user?.avatarBase64 == null)
                          ? const Icon(Icons.person)
                          : null,
                      radius: 20,
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            user?.name ?? 'Usuário',
                            style: const TextStyle(fontWeight: FontWeight.bold),
                          ),
                          if ((user?.location ?? '').isNotEmpty)
                            Text(
                              user!.location!,
                              style: const TextStyle(color: AppColors.grey),
                            ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    const Icon(
                      Icons.star_border,
                      color: AppColors.primaryOrange,
                    ),
                    const SizedBox(width: 8),
                    const Text('Pontos da área:'),
                    const Spacer(),
                    Text(
                      '+$ptsArea',
                      style: const TextStyle(fontWeight: FontWeight.bold),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                Row(
                  children: [
                    const Icon(
                      Icons.map_outlined,
                      color: AppColors.primaryOrange,
                    ),
                    const SizedBox(width: 8),
                    const Text('Área:'),
                    const Spacer(),
                    Text('${(areaM2 / 1e6).toStringAsFixed(4)} km²'),
                  ],
                ),
                const SizedBox(height: 10),
                if ((user?.bio ?? '').trim().isNotEmpty)
                  Text(user!.bio!.trim()),
              ],
            ),
          ),
        );
      },
    );
  }
}

class _TerritoryClaim {
  final String ownerId;
  final DateTime lastClaimedAt;
  final DateTime lastRewardAt;

  _TerritoryClaim({
    required this.ownerId,
    required this.lastClaimedAt,
    required this.lastRewardAt,
  });

  _TerritoryClaim copyWith({
    String? ownerId,
    DateTime? lastClaimedAt,
    DateTime? lastRewardAt,
  }) {
    return _TerritoryClaim(
      ownerId: ownerId ?? this.ownerId,
      lastClaimedAt: lastClaimedAt ?? this.lastClaimedAt,
      lastRewardAt: lastRewardAt ?? this.lastRewardAt,
    );
  }

  Map<String, dynamic> toJson() => {
        'ownerId': ownerId,
        'lastClaimedAt': lastClaimedAt.toIso8601String(),
        'lastRewardAt': lastRewardAt.toIso8601String(),
      };

  static _TerritoryClaim fromJson(Map<String, dynamic> json) => _TerritoryClaim(
        ownerId: json['ownerId'] as String,
        lastClaimedAt: DateTime.tryParse(json['lastClaimedAt'] as String? ?? '') ??
            DateTime.now(),
        lastRewardAt: DateTime.tryParse(json['lastRewardAt'] as String? ?? '') ??
            DateTime.now(),
      );
}

class _ClusterAgg {
  int count = 0;
  double latSum = 0;
  double lngSum = 0;
  bool? hasMine;
}

class _TerritorySummaryCard extends StatelessWidget {
  final int capturedCount;
  final int capturePoints;
  final int passiveBankPoints;
  final double adjacencyStep;
  final double adjacencyCap;
  final double yieldPerMinuteFactor;
  final bool isExpanded;
  final VoidCallback onToggle;

  const _TerritorySummaryCard({
    super.key,
    required this.capturedCount,
    required this.capturePoints,
    required this.passiveBankPoints,
    required this.adjacencyStep,
    required this.adjacencyCap,
    required this.yieldPerMinuteFactor,
    required this.isExpanded,
    required this.onToggle,
  });

  @override
  Widget build(BuildContext context) {
    final total = capturePoints + passiveBankPoints;
    return Card(
      elevation: 6,
      color: Colors.white,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            InkWell(
              onTap: onToggle,
              child: Row(
                children: [
                  const Icon(Icons.map_outlined, color: AppColors.primaryOrange),
                  const SizedBox(width: 8),
                  const Text(
                    'Domínio de Território',
                    style: TextStyle(
                      color: AppColors.darkBlue,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const Spacer(),
                  Text(
                    '+$total pts',
                    style: const TextStyle(
                      color: AppColors.primaryOrange,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(width: 6),
                  Icon(
                    isExpanded
                        ? Icons.keyboard_arrow_up
                        : Icons.keyboard_arrow_down,
                    color: AppColors.darkBlue,
                  ),
                ],
              ),
            ),
            AnimatedCrossFade(
              crossFadeState: isExpanded
                  ? CrossFadeState.showSecond
                  : CrossFadeState.showFirst,
              duration: const Duration(milliseconds: 250),
              firstChild: Padding(
                padding: const EdgeInsets.only(top: 6.0),
                child: Text(
                  '$capturedCount capturas • +$capturePoints pts captura',
                  style: const TextStyle(
                    color: AppColors.darkBlue,
                    fontSize: 12,
                  ),
                ),
              ),
              secondChild: Padding(
                padding: const EdgeInsets.only(top: 10.0),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        const Text(
                          'Capturados neste trajeto:',
                          style: TextStyle(color: AppColors.darkBlue),
                        ),
                        const Spacer(),
                        Text(
                          '$capturedCount',
                          style: const TextStyle(fontWeight: FontWeight.bold),
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    Row(
                      children: [
                        const Text(
                          'Pontos por captura:',
                          style: TextStyle(color: AppColors.darkBlue),
                        ),
                        const Spacer(),
                        Text(
                          '+$capturePoints',
                          style: const TextStyle(fontWeight: FontWeight.bold),
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    Row(
                      children: [
                        const Text(
                          'Pontos recorrentes prontos:',
                          style: TextStyle(color: AppColors.darkBlue),
                        ),
                        const Spacer(),
                        Text(
                          '+$passiveBankPoints',
                          style: const TextStyle(fontWeight: FontWeight.bold),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Text(
                      'Bônus por vizinho: +${(adjacencyStep * 100).toStringAsFixed(0)}% por célula adjacente (máx ${adjacencyCap.toStringAsFixed(1)}x). '
                      'Rendimento recorrente ~${(yieldPerMinuteFactor * 100).toStringAsFixed(0)}%/min enquanto você mantiver a célula.',
                      style: const TextStyle(
                        color: AppColors.grey,
                        fontSize: 12,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// Widget para o painel de estatísticas que pode ser expandido ou recolhido.
class _ExpandableStatsPanel extends StatefulWidget {
  final RunState runState;
  final String durationText;
  final String distanceText;
  final String speedText;

  const _ExpandableStatsPanel({
    super.key,
    required this.runState,
    required this.durationText,
    required this.distanceText,
    required this.speedText,
  });

  @override
  State<_ExpandableStatsPanel> createState() => _ExpandableStatsPanelState();
}

class _ExpandableStatsPanelState extends State<_ExpandableStatsPanel> {
  bool _isExpanded = true;

  // Alterna o estado de expansão do painel.
  void _toggleExpanded() {
    setState(() => _isExpanded = !_isExpanded);
  }

  @override
  Widget build(BuildContext context) {
    return Card(
      elevation: 8,
      shadowColor: Colors.black38,
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
      margin: EdgeInsets.zero,
      child: Column(
        children: [
          // Cabeçalho do painel, que é clicável para expandir/recolher.
          InkWell(
            onTap: _toggleExpanded,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
              color: AppColors.primaryOrange,
              child: Row(
                children: [
                  Text(
                    widget.runState == RunState.running
                        ? 'Em Andamento'
                        : 'Pausado',
                    style: const TextStyle(
                      color: AppColors.darkBlue,
                      fontWeight: FontWeight.bold,
                      fontSize: 18,
                    ),
                  ),
                  const Spacer(),
                  Icon(
                    _isExpanded
                        ? Icons.keyboard_arrow_down
                        : Icons.keyboard_arrow_up,
                    color: AppColors.darkBlue,
                  ),
                ],
              ),
            ),
          ),
          // Conteúdo do painel que é animado ao expandir/recolher.
          AnimatedSize(
            duration: const Duration(milliseconds: 300),
            curve: Curves.easeInOut,
            child: _isExpanded
                ? _buildStatsContent()
                : const SizedBox(width: double.infinity),
          ),
        ],
      ),
    );
  }

  // Constrói a seção de estatísticas (tempo, distância, velocidade).
  Widget _buildStatsContent() {
    return Container(
      color: AppColors.white,
      padding: const EdgeInsets.symmetric(vertical: 24.0),
      child: Row(
        children: [
          Expanded(
            child: StatItem(
              value: widget.durationText,
              label: 'Tempo',
              valueFontSize: 28,
            ),
          ),
          Expanded(
            child: StatItem(
              value: widget.distanceText,
              label: 'Distância (km)',
            ),
          ),
          Expanded(
            child: StatItem(
              value: widget.speedText,
              label: 'Velocidade (km/h)',
            ),
          ),
        ],
      ),
    );
  }
}

// Widget para exibir um item de estatística individual (valor e rótulo).
class StatItem extends StatelessWidget {
  final String value;
  final String label;
  final double valueFontSize;

  const StatItem({
    super.key,
    required this.value,
    required this.label,
    this.valueFontSize = 30.0,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Text(
          value,
          style: TextStyle(
            color: AppColors.darkBlue,
            fontSize: valueFontSize,
            fontWeight: FontWeight.bold,
            fontFamily:
                'RobotoMono', // Fonte monoespaçada para melhor alinhamento.
          ),
        ),
        Text(
          label,
          style: const TextStyle(color: AppColors.darkBlue, fontSize: 14),
        ),
      ],
    );
  }
}
