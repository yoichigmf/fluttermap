import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

class LayerCategory {
  final String id;
  final String name;
  final String file;
  final String? format;

  LayerCategory({
    required this.id,
    required this.name,
    required this.file,
    this.format,
  });

  factory LayerCategory.fromJson(String id, Map<String, dynamic> json) {
    return LayerCategory(
      id: id,
      name: json['name'] as String,
      file: json['file'] as String,
      format: json['format'] as String?,
    );
  }
}

class OverlayLayer {
  final String id;
  final String name;
  final String type;
  final Map<String, dynamic> source;
  final Map<String, dynamic> layer;
  final bool defaultVisible;
  final Map<String, dynamic>? legend;

  OverlayLayer({
    required this.id,
    required this.name,
    required this.type,
    required this.source,
    required this.layer,
    required this.defaultVisible,
    this.legend,
  });

  factory OverlayLayer.fromJson(String id, Map<String, dynamic> json) {
    // 凡例情報を取得（最上位のlegendフィールド、またはsource内のlegenditemsから）
    Map<String, dynamic>? legendInfo = json['legend'] as Map<String, dynamic>?;

    // 最上位にlegendがない場合、source内のlegenditemsをチェック
    if (legendInfo == null) {
      final source = json['source'] as Map<String, dynamic>?;
      if (source != null && source.containsKey('legenditems')) {
        final legenditems = source['legenditems'] as Map<String, dynamic>?;
        if (legenditems != null && legenditems.containsKey('legendImage')) {
          // legendImageをimage typeの凡例に変換
          legendInfo = {
            'type': 'image',
            'content': legenditems['legendImage'] as String,
          };
        }
      }
    }

    return OverlayLayer(
      id: id,
      name: json['name'] as String,
      type: json['type'] as String,
      source: json['source'] as Map<String, dynamic>,
      layer: json['layer'] as Map<String, dynamic>,
      defaultVisible: json['defaultVisible'] as bool? ?? false,
      legend: legendInfo,
    );
  }
}

/// レイヤーカタログのコンテンツ部分のみを表示するウィジェット（ドラッグ可能ダイアログ用）
class LayerCatalogContent extends StatefulWidget {
  final Function(String layerId, OverlayLayer layer, bool isEnabled) onLayerToggle;
  final Map<String, bool> initialEnabledLayers;

  const LayerCatalogContent({
    super.key,
    required this.onLayerToggle,
    this.initialEnabledLayers = const {},
  });

  @override
  State<LayerCatalogContent> createState() => _LayerCatalogContentState();
}

class _LayerCatalogContentState extends State<LayerCatalogContent> {
  List<LayerCategory> categories = [];
  Map<String, List<OverlayLayer>> categoryLayers = {};
  Map<String, bool> expandedCategories = {};
  Map<String, bool> enabledLayers = {};
  bool isLoading = true;
  String? errorMessage;

  @override
  void initState() {
    super.initState();
    // 初期状態を設定
    enabledLayers = Map<String, bool>.from(widget.initialEnabledLayers);
    _loadLayerCatalog();
  }

  /// layercat.jsonを読み込んでカテゴリー一覧を取得
  Future<void> _loadLayerCatalog() async {
    try {
      final String catalogJsonString = await rootBundle.loadString('public/layercat.json');
      final Map<String, dynamic> catalogData = json.decode(catalogJsonString);
      final Map<String, dynamic> layercatalogfiles = catalogData['layercatalogfiles'] as Map<String, dynamic>;

      setState(() {
        categories = layercatalogfiles.entries
            .map((entry) => LayerCategory.fromJson(entry.key, entry.value as Map<String, dynamic>))
            .toList();
      });

      // 各カテゴリーのレイヤーファイルを読み込む
      for (var category in categories) {
        await _loadCategoryLayers(category);
      }

      setState(() {
        isLoading = false;
      });
    } catch (e) {
      setState(() {
        errorMessage = 'カタログの読み込みに失敗しました: $e';
        isLoading = false;
      });
      debugPrint('Error loading layer catalog: $e');
    }
  }

  /// カテゴリーのレイヤーファイルを読み込む
  Future<void> _loadCategoryLayers(LayerCategory category) async {
    try {
      final String filePath = category.file.startsWith('public/')
          ? category.file
          : 'public/${category.file}';

      final String layersJsonString = await rootBundle.loadString(filePath);
      final Map<String, dynamic> layersData = json.decode(layersJsonString);
      final Map<String, dynamic> overlayLayers = layersData['overlayLayers'] as Map<String, dynamic>;

      final List<OverlayLayer> layers = overlayLayers.entries
          .map((entry) => OverlayLayer.fromJson(entry.key, entry.value as Map<String, dynamic>))
          .toList();

      if (!mounted) return;

      setState(() {
        categoryLayers[category.id] = layers;
        expandedCategories[category.id] = false;

        // まだ設定されていないレイヤーのみデフォルト値を設定
        for (var layer in layers) {
          if (!enabledLayers.containsKey(layer.id)) {
            enabledLayers[layer.id] = layer.defaultVisible;
            if (layer.defaultVisible) {
              widget.onLayerToggle(layer.id, layer, true);
            }
          }
        }
      });
    } catch (e) {
      debugPrint('Error loading category layers for ${category.id}: $e');
    }
  }

  /// レイヤーのチェックボックス切り替え
  void _toggleLayer(String categoryId, OverlayLayer layer, bool? value) {
    if (value == null) return;

    setState(() {
      enabledLayers[layer.id] = value;
    });

    widget.onLayerToggle(layer.id, layer, value);
  }

  /// カテゴリーの展開/折りたたみ
  void _toggleCategory(String categoryId) {
    setState(() {
      expandedCategories[categoryId] = !(expandedCategories[categoryId] ?? false);
    });
  }

  @override
  Widget build(BuildContext context) {
    if (isLoading) {
      return Container(
        padding: const EdgeInsets.all(24),
        child: const Column(
          mainAxisSize: MainAxisSize.min,
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            CircularProgressIndicator(),
            SizedBox(height: 16),
            Text('レイヤーカタログを読み込み中...'),
          ],
        ),
      );
    }

    if (errorMessage != null) {
      return Container(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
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
      );
    }

    return Padding(
      padding: const EdgeInsets.all(16),
      child: ListView.builder(
        itemCount: categories.length,
        itemBuilder: (context, index) {
          final category = categories[index];
          final layers = categoryLayers[category.id] ?? [];
          final isExpanded = expandedCategories[category.id] ?? false;

          return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              ListTile(
                leading: Icon(
                  isExpanded ? Icons.expand_more : Icons.chevron_right,
                ),
                title: Text(
                  category.name,
                  style: const TextStyle(
                    fontWeight: FontWeight.bold,
                    fontSize: 16,
                  ),
                ),
                onTap: () => _toggleCategory(category.id),
              ),
              if (isExpanded)
                ...layers.map((layer) {
                  final isEnabled = enabledLayers[layer.id] ?? false;
                  return Padding(
                    padding: const EdgeInsets.only(left: 32),
                    child: CheckboxListTile(
                      value: isEnabled,
                      title: Text(layer.name),
                      onChanged: (value) => _toggleLayer(category.id, layer, value),
                      controlAffinity: ListTileControlAffinity.leading,
                    ),
                  );
                }).toList(),
              const Divider(),
            ],
          );
        },
      ),
    );
  }
}

class LayerCatalogDialog extends StatefulWidget {
  final Function(String layerId, OverlayLayer layer, bool isEnabled) onLayerToggle;
  final Map<String, bool> initialEnabledLayers;

  const LayerCatalogDialog({
    super.key,
    required this.onLayerToggle,
    this.initialEnabledLayers = const {},
  });

  @override
  State<LayerCatalogDialog> createState() => _LayerCatalogDialogState();
}

class _LayerCatalogDialogState extends State<LayerCatalogDialog> {
  @override
  Widget build(BuildContext context) {
    return Dialog(
      child: Container(
        width: 400,
        height: 500,
        child: Column(
          children: [
            Container(
              padding: const EdgeInsets.all(16),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Text(
                    'レイヤーカタログ',
                    style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
                  ),
                  IconButton(
                    icon: const Icon(Icons.close),
                    onPressed: () => Navigator.of(context).pop(),
                  ),
                ],
              ),
            ),
            const Divider(height: 1),
            Expanded(
              child: LayerCatalogContent(
                onLayerToggle: widget.onLayerToggle,
                initialEnabledLayers: widget.initialEnabledLayers,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
