import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:maplibre/maplibre.dart';
import 'package:geolocator/geolocator.dart' as geo;
import 'layer_catalog_dialog.dart';
import 'draggable_dialog.dart';

class MapStyle {
  final String id;
  final String name;
  final String? url;
  final Map<String, dynamic>? style;

  MapStyle({required this.id, required this.name, this.url, this.style});

  factory MapStyle.fromJson(String id, Map<String, dynamic> json) {
    return MapStyle(
      id: id,
      name: json['name'] as String,
      url: json['url'] as String?,
      style: json['style'] as Map<String, dynamic>?,
    );
  }
}

class MapScreen extends StatefulWidget {
  const MapScreen({super.key});

  @override
  State<MapScreen> createState() => _MapScreenState();
}

class _MapScreenState extends State<MapScreen> {
  MapController? mapController;
  String? styleJson;
  bool isLoading = true;
  String? errorMessage;
  List<MapStyle> availableStyles = [];
  String currentStyleName = '国土地理院ベクトルタイル地図';
  Map<String, bool> activeLayers = {};
  Map<String, OverlayLayer> layerDefinitions = {};
  // 初期表示位置（デフォルトは東京駅）
  Geographic initialCenter = Geographic(lon: 139.7671, lat: 35.6812);
  // ライセンス表示状態
  bool showLicenses = false;
  // ダイアログの表示状態と位置
  bool showStyleDialog = false;
  bool showLayerDialog = false;
  bool showLegendDialog = false;
  Offset styleDialogPosition = const Offset(50, 100);
  Offset layerDialogPosition = const Offset(50, 100);
  Offset legendDialogPosition = const Offset(100, 150);

  @override
  void initState() {
    super.initState();
    _getCurrentLocation();
    _loadAvailableStyles();
  }

  /// 現在位置を取得
  Future<void> _getCurrentLocation() async {
    try {
      // 位置情報サービスが有効かチェック
      bool serviceEnabled = await geo.Geolocator.isLocationServiceEnabled();
      if (!serviceEnabled) {
        debugPrint('位置情報サービスが無効です。東京駅を使用します。');
        return;
      }

      // 位置情報の権限をチェック
      geo.LocationPermission permission = await geo.Geolocator.checkPermission();
      if (permission == geo.LocationPermission.denied) {
        permission = await geo.Geolocator.requestPermission();
        if (permission == geo.LocationPermission.denied) {
          debugPrint('位置情報の権限が拒否されました。東京駅を使用します。');
          return;
        }
      }

      if (permission == geo.LocationPermission.deniedForever) {
        debugPrint('位置情報の権限が永久に拒否されています。東京駅を使用します。');
        return;
      }

      // 現在位置を取得
      geo.Position position = await geo.Geolocator.getCurrentPosition(
        locationSettings: const geo.LocationSettings(
          accuracy: geo.LocationAccuracy.high,
          timeLimit: Duration(seconds: 10),
        ),
      );

      final currentLocation = Geographic(lon: position.longitude, lat: position.latitude);
      setState(() {
        initialCenter = currentLocation;
      });
      debugPrint('現在位置を取得しました: (${position.latitude}, ${position.longitude})');

      // マップコントローラーが利用可能な場合、カメラを現在位置に移動
      if (mapController != null) {
        await mapController!.moveCamera(
          center: currentLocation,
          zoom: 14.0,
        );
        debugPrint('カメラを現在位置に移動しました');
      }
    } catch (e) {
      debugPrint('現在位置の取得に失敗しました: $e。東京駅を使用します。');
    }
  }

  /// map-styles.jsonを読み込んで利用可能なスタイル一覧を取得
  Future<void> _loadAvailableStyles() async {
    try {
      final String stylesJsonString = await rootBundle.loadString('public/map-styles.json');
      final Map<String, dynamic> stylesData = json.decode(stylesJsonString);
      final Map<String, dynamic> styles = stylesData['styles'] as Map<String, dynamic>;

      setState(() {
        availableStyles = styles.entries
            .map((entry) => MapStyle.fromJson(entry.key, entry.value as Map<String, dynamic>))
            .toList();
      });

      // デフォルトスタイルを読み込み
      await _loadMapStyle('public/std.json');
    } catch (e) {
      setState(() {
        errorMessage = 'スタイル一覧の読み込みに失敗しました: $e';
        isLoading = false;
      });
      debugPrint('Error loading styles: $e');
    }
  }

  /// 指定されたスタイルファイルを読み込む
  Future<void> _loadMapStyle(String stylePath) async {
    try {
      final String jsonString = await rootBundle.loadString(stylePath);
      setState(() {
        styleJson = jsonString;
        isLoading = false;
      });
    } catch (e) {
      setState(() {
        errorMessage = 'スタイルファイルの読み込みに失敗しました: $e';
        isLoading = false;
      });
      debugPrint('Error loading style: $e');
    }
  }

  /// スタイルを切り替える
  Future<void> _changeMapStyle(MapStyle style) async {
    try {
      String? newStyleJson;

      if (style.url != null) {
        // URLが指定されている場合
        if (style.url!.startsWith('http')) {
          // 外部URLの場合はそのまま使用
          newStyleJson = style.url;
        } else {
          // ローカルファイルの場合
          newStyleJson = await rootBundle.loadString('public${style.url}');
        }
      } else if (style.style != null) {
        // スタイルが直接定義されている場合
        newStyleJson = json.encode(style.style);
      }

      if (newStyleJson != null && mapController != null) {
        mapController!.setStyle(newStyleJson);
        setState(() {
          currentStyleName = style.name;
        });
        debugPrint('Style changed to: ${style.name}');

        // スタイル変更後、有効なオーバーレイレイヤーを再表示
        // 少し待ってからレイヤーを追加（スタイルの読み込みを待つ）
        await Future.delayed(const Duration(milliseconds: 500));
        await _reapplyOverlayLayers();
      }
    } catch (e) {
      debugPrint('Error changing style: $e');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('スタイルの切り替えに失敗しました: $e')),
        );
      }
    }
  }

  /// 有効なオーバーレイレイヤーを再適用
  Future<void> _reapplyOverlayLayers() async {
    for (var entry in activeLayers.entries) {
      if (entry.value && layerDefinitions.containsKey(entry.key)) {
        try {
          await _addOverlayLayer(entry.key, layerDefinitions[entry.key]!);
          debugPrint('Reapplied layer: ${entry.key}');
        } catch (e) {
          debugPrint('Error reapplying layer ${entry.key}: $e');
        }
      }
    }
  }

  /// スタイル選択ダイアログを表示
  void _showStyleSelectionDialog() {
    setState(() {
      showStyleDialog = true;
    });
  }

  /// レイヤーカタログダイアログを表示
  void _showLayerCatalogDialog() {
    setState(() {
      showLayerDialog = true;
    });
  }

  /// スタイル選択ダイアログのコンテンツを構築
  Widget _buildStyleSelectionContent() {
    return Padding(
      padding: const EdgeInsets.all(16),
      child: ListView.builder(
        itemCount: availableStyles.length,
        itemBuilder: (context, index) {
          final style = availableStyles[index];
          final isSelected = style.name == currentStyleName;
          return ListTile(
            title: Text(style.name),
            leading: Icon(
              isSelected ? Icons.radio_button_checked : Icons.radio_button_unchecked,
              color: isSelected ? Theme.of(context).primaryColor : null,
            ),
            onTap: () {
              setState(() {
                showStyleDialog = false;
              });
              _changeMapStyle(style);
            },
          );
        },
      ),
    );
  }

  /// 凡例ダイアログを表示
  void _showLegendDialog() {
    setState(() {
      showLegendDialog = true;
    });
  }

  /// 表示中のレイヤーの凡例を取得
  List<Map<String, dynamic>> _getActiveLegends() {
    final List<Map<String, dynamic>> legends = [];

    for (var entry in activeLayers.entries) {
      if (entry.value && layerDefinitions.containsKey(entry.key)) {
        final layer = layerDefinitions[entry.key]!;
        if (layer.legend != null) {
          legends.add({
            'layerName': layer.name,
            'legend': layer.legend,
          });
        }
      }
    }

    return legends;
  }

  /// 凡例ダイアログのコンテンツを構築
  Widget _buildLegendContent() {
    final legends = _getActiveLegends();

    if (legends.isEmpty) {
      return const Padding(
        padding: EdgeInsets.all(24),
        child: Center(
          child: Text(
            '表示中のレイヤーに凡例はありません',
            style: TextStyle(color: Colors.grey),
          ),
        ),
      );
    }

    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: legends.map((legendInfo) {
          final layerName = legendInfo['layerName'] as String;
          final legend = legendInfo['legend'] as Map<String, dynamic>;
          final legendType = legend['type'] as String?;
          final legendContent = legend['content'] as String?;

          return Card(
            margin: const EdgeInsets.only(bottom: 12),
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    layerName,
                    style: const TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 8),
                  if (legendType == 'html' && legendContent != null)
                    Text(
                      '※ HTML凡例: $legendContent',
                      style: const TextStyle(fontSize: 12, color: Colors.grey),
                    )
                  else if (legendType == 'image' && legendContent != null)
                    Image.network(
                      legendContent,
                      loadingBuilder: (context, child, loadingProgress) {
                        if (loadingProgress == null) return child;
                        return Center(
                          child: CircularProgressIndicator(
                            value: loadingProgress.expectedTotalBytes != null
                                ? loadingProgress.cumulativeBytesLoaded /
                                    loadingProgress.expectedTotalBytes!
                                : null,
                          ),
                        );
                      },
                      errorBuilder: (context, error, stackTrace) {
                        return Text(
                          '※ 画像の読み込みに失敗しました: $legendContent',
                          style: const TextStyle(fontSize: 12, color: Colors.red),
                        );
                      },
                    )
                  else
                    const Text(
                      '凡例情報が不正です',
                      style: TextStyle(fontSize: 12, color: Colors.red),
                    ),
                ],
              ),
            ),
          );
        }).toList(),
      ),
    );
  }

  /// オーバーレイレイヤーの追加/削除
  void _toggleOverlayLayer(String layerId, OverlayLayer layer, bool isEnabled) {
    if (mapController == null) return;

    try {
      // レイヤー定義を保存
      layerDefinitions[layerId] = layer;

      if (isEnabled) {
        // レイヤーを追加
        _addOverlayLayer(layerId, layer);
        setState(() {
          activeLayers[layerId] = true;
        });
        debugPrint('Layer added: $layerId (${layer.name})');
      } else {
        // レイヤーを削除
        _removeOverlayLayer(layerId);
        setState(() {
          activeLayers[layerId] = false;
        });
        debugPrint('Layer removed: $layerId (${layer.name})');
      }
    } catch (e) {
      debugPrint('Error toggling layer $layerId: $e');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('レイヤーの切り替えに失敗しました: $e')),
        );
      }
    }
  }

  /// オーバーレイレイヤーを追加
  Future<void> _addOverlayLayer(String layerId, OverlayLayer layer) async {
    if (mapController == null || mapController!.style == null) return;

    try {
      final sourceData = layer.source;
      final sourceType = sourceData['type'] as String;
      final tiles = (sourceData['tiles'] as List?)?.cast<String>() ?? [];

      // 同じタイルURLを使用している場合は、既存のソースを再利用
      // タイルURLからソースIDを生成（同じURLは同じソースを共有）
      String sourceId;
      if (tiles.isNotEmpty) {
        // タイルURL全体からソースIDを生成
        sourceId = 'vector-source-${tiles[0].hashCode.abs()}';
      } else {
        sourceId = 'source-$layerId';
      }

      // ソースを追加（既に存在する場合はエラーが発生するが無視）
      try {
        Source source;

        if (sourceType == 'raster') {
          source = RasterSource(
            id: sourceId,
            tiles: tiles,
            attribution: sourceData['attribution'] as String?,
            minZoom: (sourceData['minzoom'] as num?)?.toDouble() ?? 0,
            maxZoom: (sourceData['maxzoom'] as num?)?.toDouble() ?? 22,
            tileSize: (sourceData['tileSize'] as num?)?.toInt() ?? 256,
          );
        } else {
          // vector source
          source = VectorSource(
            id: sourceId,
            tiles: tiles,
            attribution: sourceData['attribution'] as String?,
            minZoom: (sourceData['minzoom'] as num?)?.toDouble() ?? 0,
            maxZoom: (sourceData['maxzoom'] as num?)?.toDouble() ?? 22,
          );
        }
        await mapController!.style!.addSource(source);
        debugPrint('Created new source: $sourceId with tiles: $tiles');
      } catch (e) {
        // ソースが既に存在する場合はエラーが出るが、それは問題ない
        debugPrint('Source may already exist: $sourceId (error: $e)');
      }

      // レイヤー定義を作成
      final layerDef = layer.layer;
      final layerType = layerDef['type'] as String;
      final sourceLayer = layerDef['source-layer'] as String?;
      var paint = Map<String, Object>.from(layerDef['paint'] as Map<String, dynamic>? ?? {});
      var layout = Map<String, Object>.from(layerDef['layout'] as Map<String, dynamic>? ?? {});

      // レイヤーレベルのminzoom, maxzoom, filterを取得
      final minZoom = (layerDef['minzoom'] as num?)?.toDouble();
      final maxZoom = (layerDef['maxzoom'] as num?)?.toDouble();
      final filter = layerDef['filter'];

      // source-layerが指定されている場合はlayoutに追加
      if (sourceLayer != null) {
        layout['source-layer'] = sourceLayer;
      }

      // レイヤータイプに応じて適切なStyleLayerを作成
      StyleLayer styleLayer;
      if (layerType == 'fill') {
        styleLayer = FillStyleLayer(
          id: layerId,
          sourceId: sourceId,
          paint: paint,
          layout: layout,
        );
      } else if (layerType == 'line') {
        styleLayer = LineStyleLayer(
          id: layerId,
          sourceId: sourceId,
          paint: paint,
          layout: layout,
        );
      } else if (layerType == 'symbol') {
        styleLayer = SymbolStyleLayer(
          id: layerId,
          sourceId: sourceId,
          paint: paint,
          layout: layout,
        );
      } else if (layerType == 'raster') {
        styleLayer = RasterStyleLayer(
          id: layerId,
          sourceId: sourceId,
          paint: paint,
          layout: layout,
        );
      } else {
        throw Exception('Unsupported layer type: $layerType');
      }

      await mapController!.style!.addLayer(styleLayer);
      debugPrint('Added layer: $layerId with source: $sourceId');
    } catch (e) {
      debugPrint('Error adding layer $layerId: $e');
      rethrow;
    }
  }

  /// オーバーレイレイヤーを削除
  Future<void> _removeOverlayLayer(String layerId) async {
    if (mapController == null || mapController!.style == null) return;

    try {
      // レイヤーを削除
      await mapController!.style!.removeLayer(layerId);
      debugPrint('Removed layer: $layerId');

      // ソースの削除は行わない（他のレイヤーが同じソースを使っている可能性があるため）
      // PMTilesの場合、複数のレイヤーが同じソースを共有しているので、
      // ソースは削除せずにレイヤーのみ削除する
    } catch (e) {
      debugPrint('Error removing layer $layerId: $e');
      rethrow;
    }
  }

  /// 現在表示中の地図のライセンス情報を取得
  List<String> _getCurrentLicenses() {
    final Set<String> licenses = {};

    try {
      // 現在のスタイルJSONからライセンスを抽出
      if (styleJson != null) {
        final Map<String, dynamic> style = json.decode(styleJson!);
        final Map<String, dynamic>? sources = style['sources'] as Map<String, dynamic>?;

        if (sources != null) {
          for (var source in sources.values) {
            if (source is Map<String, dynamic>) {
              final String? attribution = source['attribution'] as String?;
              if (attribution != null && attribution.isNotEmpty) {
                licenses.add(attribution);
              }
            }
          }
        }
      }

      // 有効なオーバーレイレイヤーのライセンスを抽出
      for (var entry in activeLayers.entries) {
        if (entry.value && layerDefinitions.containsKey(entry.key)) {
          final layer = layerDefinitions[entry.key]!;
          final String? attribution = layer.source['attribution'] as String?;
          if (attribution != null && attribution.isNotEmpty) {
            licenses.add(attribution);
          }
        }
      }
    } catch (e) {
      debugPrint('Error extracting licenses: $e');
    }

    return licenses.toList()..sort();
  }

  @override
  Widget build(BuildContext context) {
    if (isLoading) {
      return const Scaffold(
        body: Center(
          child: CircularProgressIndicator(),
        ),
      );
    }

    if (errorMessage != null) {
      return Scaffold(
        appBar: AppBar(
          title: const Text('地図'),
        ),
        body: Center(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Icon(Icons.error_outline, size: 48, color: Colors.red),
              const SizedBox(height: 16),
              Text(
                errorMessage!,
                textAlign: TextAlign.center,
                style: const TextStyle(color: Colors.red),
              ),
            ],
          ),
        ),
      );
    }

    return Scaffold(
      appBar: AppBar(
        title: Text(currentStyleName),
        backgroundColor: Theme.of(context).colorScheme.inversePrimary,
      ),
      body: Stack(
        children: [
          MapLibreMap(
            options: MapOptions(
              initStyle: styleJson!,
              initCenter: initialCenter, // 現在位置または東京駅
              initZoom: 10.0,
              minZoom: 4.0,
              maxZoom: 16.0,
            ),
            onMapCreated: (controller) {
              mapController = controller;
              debugPrint('Map created successfully');
            },
            onStyleLoaded: (controller) async {
              debugPrint('Map style loaded');
              // スタイル読み込み後、現在位置が取得済みの場合はカメラを移動
              // デフォルト値（東京駅）と異なる場合のみ移動
              if (initialCenter.lon != 139.7671 || initialCenter.lat != 35.6812) {
                if (mapController != null) {
                  await mapController!.moveCamera(
                    center: initialCenter,
                    zoom: 14.0,
                  );
                  debugPrint('スタイル読み込み後、カメラを現在位置に移動しました');
                }
              }
            },
          ),
          // 左上のスタイル切り替えボタン
          Positioned(
            top: 16,
            left: 16,
            child: FloatingActionButton(
              heroTag: 'style_selector',
              onPressed: _showStyleSelectionDialog,
              tooltip: '地図スタイルを変更',
              child: const Icon(Icons.layers),
            ),
          ),
          // 左上のレイヤーカタログボタン（スタイル切り替えボタンの下）
          Positioned(
            top: 88,
            left: 16,
            child: FloatingActionButton(
              heroTag: 'layer_catalog',
              onPressed: _showLayerCatalogDialog,
              tooltip: 'レイヤーカタログ',
              child: const Icon(Icons.view_list),
            ),
          ),
          // 左上の凡例ボタン（レイヤーカタログボタンの下）
          Positioned(
            top: 160,
            left: 16,
            child: FloatingActionButton(
              heroTag: 'legend',
              onPressed: _showLegendDialog,
              tooltip: '凡例',
              child: const Icon(Icons.info),
            ),
          ),
          // スタイル選択ダイアログ（ドラッグ可能）
          if (showStyleDialog)
            DraggableDialog(
              position: styleDialogPosition,
              onPositionChanged: (newPosition) {
                setState(() {
                  styleDialogPosition = newPosition;
                });
              },
              onClose: () {
                setState(() {
                  showStyleDialog = false;
                });
              },
              title: '地図スタイルを選択',
              width: 350,
              height: 400,
              child: _buildStyleSelectionContent(),
            ),
          // レイヤーカタログダイアログ（ドラッグ可能）
          if (showLayerDialog)
            DraggableDialog(
              position: layerDialogPosition,
              onPositionChanged: (newPosition) {
                setState(() {
                  layerDialogPosition = newPosition;
                });
              },
              onClose: () {
                setState(() {
                  showLayerDialog = false;
                });
              },
              title: 'レイヤーカタログ',
              width: 400,
              height: 500,
              child: LayerCatalogContent(
                onLayerToggle: _toggleOverlayLayer,
                initialEnabledLayers: Map<String, bool>.from(activeLayers),
              ),
            ),
          // 凡例ダイアログ（ドラッグ可能）
          if (showLegendDialog)
            DraggableDialog(
              position: legendDialogPosition,
              onPositionChanged: (newPosition) {
                setState(() {
                  legendDialogPosition = newPosition;
                });
              },
              onClose: () {
                setState(() {
                  showLegendDialog = false;
                });
              },
              title: '凡例',
              width: 400,
              height: 450,
              child: _buildLegendContent(),
            ),
          // ライセンス情報バー（画面最下部）
          Positioned(
            bottom: 0,
            left: 0,
            right: 0,
            child: Container(
              color: Colors.white.withOpacity(0.9),
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
              child: Row(
                children: [
                  // ライセンス表示切り替えボタン（左端）
                  Material(
                    color: Colors.transparent,
                    child: InkWell(
                      onTap: () {
                        setState(() {
                          showLicenses = !showLicenses;
                        });
                      },
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              showLicenses ? Icons.expand_more : Icons.info_outline,
                              size: 16,
                            ),
                            const SizedBox(width: 4),
                            const Text(
                              'ⓒ',
                              style: TextStyle(fontSize: 14, fontWeight: FontWeight.bold),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                  // ライセンステキスト（表示時のみ）
                  if (showLicenses)
                    Expanded(
                      child: SingleChildScrollView(
                        scrollDirection: Axis.horizontal,
                        child: Text(
                          _getCurrentLicenses().join(' | '),
                          style: const TextStyle(fontSize: 11),
                          maxLines: 1,
                          overflow: TextOverflow.visible,
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),
        ],
      ),
      floatingActionButton: Column(
        mainAxisAlignment: MainAxisAlignment.end,
        children: [
          FloatingActionButton(
            heroTag: 'zoom_in',
            onPressed: () async {
              if (mapController != null) {
                final currentZoom = await mapController!.getCamera().zoom;
                await mapController!.moveCamera(
                  zoom: currentZoom + 1,
                );
              }
            },
            child: const Icon(Icons.add),
          ),
          const SizedBox(height: 8),
          FloatingActionButton(
            heroTag: 'zoom_out',
            onPressed: () async {
              if (mapController != null) {
                final currentZoom = await mapController!.getCamera().zoom;
                await mapController!.moveCamera(
                  zoom: currentZoom - 1,
                );
              }
            },
            child: const Icon(Icons.remove),
          ),
          // ライセンスバーと重ならないように余白を追加
          const SizedBox(height: 32),
        ],
      ),
    );
  }
}
