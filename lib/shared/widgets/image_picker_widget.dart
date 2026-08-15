import 'dart:async';
import 'dart:io';
import 'dart:ui' as ui;
import 'package:locallink/shared/utils/adaptive_fonts.dart';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:camera/camera.dart';
import 'package:image_picker/image_picker.dart';
import 'package:photo_manager/photo_manager.dart';
import '../../l10n/app_localizations.dart';

class AppImagePicker {
	const AppImagePicker._();

	static List<AssetEntity> _cachedRecentAssets = const <AssetEntity>[];
	static Future<void>? _assetsPrewarmFuture;
	static List<CameraDescription>? _cachedCameras;
	static bool _isPickingInProgress = false;

	static const AppImagePickResult _emptyPickResult = AppImagePickResult(
		files: <XFile>[],
		caption: '',
	);

	/// Warm up media sources so opening Add photos feels instant.
	static Future<void> prewarm() {
		return _assetsPrewarmFuture ??= _prewarmAssets();
	}

	static Future<void> _prewarmAssets() async {
		try {
			final permission = await PhotoManager.getPermissionState(
				requestOption: const PermissionRequestOption(
					androidPermission: AndroidPermission(
						type: RequestType.image,
						mediaLocation: false,
					),
				),
			);

			if (!permission.hasAccess) {
				return;
			}

			final paths = await PhotoManager.getAssetPathList(
				type: RequestType.image,
				onlyAll: true,
				hasAll: true,
			);

			if (paths.isEmpty) {
				_cachedRecentAssets = const <AssetEntity>[];
				return;
			}

			_cachedRecentAssets = await paths.first.getAssetListPaged(
				page: 0,
				size: 60,
			);
		} catch (_) {
			// Best-effort warmup.
		}
	}

	static Future<List<CameraDescription>> _getCameras() async {
		final cached = _cachedCameras;
		if (cached != null && cached.isNotEmpty) {
			return cached;
		}

		try {
			final cameras = await availableCameras();
			_cachedCameras = cameras;
			return cameras;
		} catch (_) {
			return const <CameraDescription>[];
		}
	}

	static Future<List<XFile>> pickImages(
		BuildContext context, {
		required ImagePicker picker,
		required int remainingSlots,
		required int imageQuality,
		double? maxWidth,
		double? maxHeight,
		bool requestFullMetadata = true,
	}) async {
		final result = await pickImagesWithCaption(
			context,
			picker: picker,
			remainingSlots: remainingSlots,
			imageQuality: imageQuality,
			maxWidth: maxWidth,
			maxHeight: maxHeight,
			requestFullMetadata: requestFullMetadata,
		);
		return result.files;
	}

	static Future<AppImagePickResult> pickImagesWithCaption(
		BuildContext context, {
		required ImagePicker picker,
		required int remainingSlots,
		int? totalLimit,
		required int imageQuality,
		double? maxWidth,
		double? maxHeight,
		bool requestFullMetadata = true,
		String initialCaption = '',
	}) async {
		if (_isPickingInProgress) {
			return _emptyPickResult;
		}

		if (remainingSlots <= 0) {
			return _emptyPickResult;
		}

		final isTest = WidgetsBinding.instance.runtimeType.toString().contains('Test');
		if (isTest) {
			final fallbackFiles = await picker.pickMultiImage(
				imageQuality: imageQuality,
				maxWidth: maxWidth,
				maxHeight: maxHeight,
				requestFullMetadata: requestFullMetadata,
				limit: remainingSlots,
			);
			return AppImagePickResult(
				files: fallbackFiles,
				caption: initialCaption.trim(),
			);
		}

		_isPickingInProgress = true;

		unawaited(prewarm());

		try {
			_MediaPickerResult? result;
			try {
				result = await _showTelegramStylePicker(
					context,
					remainingSlots: remainingSlots,
					totalLimit: totalLimit ?? remainingSlots,
					initialAssets: _cachedRecentAssets,
					showCaptionField: true,
					initialCaption: initialCaption,
				);
			} catch (_) {
				// If custom sheet fails on a specific device/runtime state,
				// use the default gallery picker so user flow is never blocked.
				final fallbackFiles = await picker.pickMultiImage(
					imageQuality: imageQuality,
					maxWidth: maxWidth,
					maxHeight: maxHeight,
					requestFullMetadata: requestFullMetadata,
					limit: remainingSlots,
				);
				return AppImagePickResult(
					files: fallbackFiles,
					caption: initialCaption.trim(),
				);
			}

			if (result == null) {
				return _emptyPickResult;
			}

			if (result.openCamera) {
				final captured = await picker.pickImage(
					source: ImageSource.camera,
					imageQuality: imageQuality,
					maxWidth: maxWidth,
					maxHeight: maxHeight,
					requestFullMetadata: requestFullMetadata,
				);
				if (captured == null) {
					return AppImagePickResult(
						files: const <XFile>[],
						caption: result.caption,
					);
				}
				return AppImagePickResult(
					files: <XFile>[captured],
					caption: result.caption,
				);
			}

			if (result.openSystemGallery) {
				final files = await picker.pickMultiImage(
					imageQuality: imageQuality,
					maxWidth: maxWidth,
					maxHeight: maxHeight,
					requestFullMetadata: requestFullMetadata,
					limit: remainingSlots,
				);
				return AppImagePickResult(files: files, caption: result.caption);
			}

			final files = <XFile>[];
			// captured photos (taken inline with camera) go first
			files.addAll(result.capturedFiles);
			// then gallery-selected assets
			for (final asset in result.selectedAssets) {
				if (files.length >= remainingSlots) break;
				final file = await asset.file;
				if (file == null) continue;
				files.add(XFile(file.path));
			}

			return AppImagePickResult(files: files, caption: result.caption);
		} finally {
			_isPickingInProgress = false;
		}
	}

	static Future<_MediaPickerResult?> _showTelegramStylePicker(
		BuildContext context, {
		required int remainingSlots,
		required int totalLimit,
		required List<AssetEntity> initialAssets,
		bool showCaptionField = false,
		String initialCaption = '',
	}) {
		return showModalBottomSheet<_MediaPickerResult>(
			context: context,
			useRootNavigator: true,
			isScrollControlled: true,
			useSafeArea: true,
			backgroundColor: const Color(0xFFF1F5FA),
			shape: const RoundedRectangleBorder(
				borderRadius: BorderRadius.vertical(top: Radius.circular(18)),
			),
			builder: (_) => _TelegramMediaPickerSheet(
				remainingSlots: remainingSlots,
				totalLimit: totalLimit,
				initialAssets: initialAssets,
				showCaptionField: showCaptionField,
				initialCaption: initialCaption,
			),
		);
	}
}

class AppImagePickResult {
	final List<XFile> files;
	final String caption;

	const AppImagePickResult({
		required this.files,
		required this.caption,
	});
}

class _SelItem {
	final XFile? capturedFile;
	final AssetEntity? galleryAsset;
	final int badge;

	_SelItem.captured(this.capturedFile, this.badge) : galleryAsset = null;
	_SelItem.gallery(this.galleryAsset, this.badge) : capturedFile = null;
	_SelItem._raw({this.capturedFile, this.galleryAsset, required this.badge});

	_SelItem withBadge(int b) => _SelItem._raw(
		capturedFile: capturedFile,
		galleryAsset: galleryAsset,
		badge: b,
	);
}

class _MediaPickerResult {
	final bool openCamera;
	final bool openSystemGallery;
	final List<AssetEntity> selectedAssets;
	final List<XFile> capturedFiles;
	final String caption;

	const _MediaPickerResult({
		required this.openCamera,
		this.openSystemGallery = false,
		this.selectedAssets = const <AssetEntity>[],
		this.capturedFiles = const <XFile>[],
		this.caption = '',
	});
}

class _TelegramMediaPickerSheet extends StatefulWidget {
	final int remainingSlots;
	final int totalLimit;
  final List<AssetEntity> initialAssets;
	final bool showCaptionField;
	final String initialCaption;

	const _TelegramMediaPickerSheet({
		required this.remainingSlots,
		required this.totalLimit,
    required this.initialAssets,
		this.showCaptionField = false,
		this.initialCaption = '',
  });

	@override
	State<_TelegramMediaPickerSheet> createState() =>
			_TelegramMediaPickerSheetState();
}

class _TelegramMediaPickerSheetState extends State<_TelegramMediaPickerSheet>
    with WidgetsBindingObserver {
	static const Duration _deferredHeavyInitDelay = Duration(milliseconds: 180);
	static const int _assetsPageSize = 60;
	static const double _loadMoreThresholdPixels = 420;

	bool _isLoading = true;
	bool _permissionDenied = false;
	bool _pluginUnavailable = false;
	final List<_SelItem> _selectedItems = <_SelItem>[];
	OverlayEntry? _previewOverlay;
	final List<AssetEntity> _assets = <AssetEntity>[];
	final Map<String, Future<Uint8List?>> _thumbnailFutures =
			<String, Future<Uint8List?>>{};
	final ScrollController _gridScrollController = ScrollController();
	CameraController? _cameraController;
	bool _cameraReady = false;
	bool _cameraInitFailed = false;
	List<CameraDescription> _availableCameras = const <CameraDescription>[];
	int _activeCameraIndex = 0;
	double? _sheetHeight;
	AssetPathEntity? _primaryAssetPath;
	int _loadedPage = 0;
	bool _isLoadingMoreAssets = false;
	bool _hasMoreAssets = true;
	late final TextEditingController _captionController;

	@override
	void initState() {
		super.initState();
		_captionController = TextEditingController(text: widget.initialCaption);
		WidgetsBinding.instance.addObserver(this);
		_gridScrollController.addListener(_onGridScroll);
		if (widget.initialAssets.isNotEmpty) {
			_assets
				..clear()
				..addAll(widget.initialAssets);
			_isLoading = false;
		}

		WidgetsBinding.instance.addPostFrameCallback((_) {
			Future<void>.delayed(_deferredHeavyInitDelay, () {
				if (!mounted) return;
				unawaited(_initCameraPreview());
				unawaited(_loadAssets());
			});
		});
	}

	@override
	void dispose() {
		WidgetsBinding.instance.removeObserver(this);
		_gridScrollController
			..removeListener(_onGridScroll)
			..dispose();
		_captionController.dispose();
		_cameraController?.dispose();
		_previewOverlay?.remove();
		super.dispose();
	}

	void _onGridScroll() {
		if (!_gridScrollController.hasClients ||
				!_hasMoreAssets ||
				_isLoadingMoreAssets) {
			return;
		}

		final position = _gridScrollController.position;
		final remains = position.maxScrollExtent - position.pixels;
		if (remains <= _loadMoreThresholdPixels) {
			unawaited(_loadNextAssetsPage());
		}
	}

	Future<void> _initCameraPreview() async {
		try {
			final cameras = await AppImagePicker._getCameras();
			if (cameras.isEmpty) {
				if (!mounted) return;
				setState(() {
					_cameraInitFailed = true;
				});
				return;
			}

			_availableCameras = cameras;
			final backIndex = cameras.indexWhere(
				(camera) => camera.lensDirection == CameraLensDirection.back,
			);
			if (backIndex >= 0) {
				_activeCameraIndex = backIndex;
			}

			final controller = CameraController(
				cameras[_activeCameraIndex],
				ResolutionPreset.low,
				enableAudio: false,
			);

			await controller.initialize();

			if (!mounted) {
				await controller.dispose();
				return;
			}

			setState(() {
				_cameraController = controller;
				_cameraReady = true;
				_cameraInitFailed = false;
			});
		} catch (_) {
			if (!mounted) return;
			setState(() {
				_cameraReady = false;
				_cameraInitFailed = true;
			});
		}
	}

	Future<void> _switchCamera() async {
		if (_availableCameras.length < 2) {
			return;
		}

		final nextIndex = (_activeCameraIndex + 1) % _availableCameras.length;
		final previous = _cameraController;

		setState(() {
			_cameraReady = false;
			_cameraInitFailed = false;
		});

		try {
			final controller = CameraController(
				_availableCameras[nextIndex],
				ResolutionPreset.low,
				enableAudio: false,
			);
			await controller.initialize();

			if (!mounted) {
				await controller.dispose();
				return;
			}

			await previous?.dispose();
			setState(() {
				_cameraController = controller;
				_cameraReady = true;
				_activeCameraIndex = nextIndex;
			});
		} catch (_) {
			if (!mounted) return;
			setState(() {
				_cameraInitFailed = true;
			});
		}
	}

	@override
	void didChangeAppLifecycleState(AppLifecycleState state) {
		if (state == AppLifecycleState.resumed && _permissionDenied) {
			_retryLoadAssets();
		}
	}

	Future<void> _retryLoadAssets() async {
		if (!mounted) return;
		setState(() {
			_isLoading = true;
			_permissionDenied = false;
			_pluginUnavailable = false;
		});
		await _loadAssets();
	}

	Future<void> _loadAssets() async {
		try {
			final permission = await PhotoManager.requestPermissionExtend();
			if (!permission.hasAccess) {
				if (!mounted) return;
				setState(() {
					_isLoading = false;
					_permissionDenied = true;
				});
				return;
			}

			final paths = await PhotoManager.getAssetPathList(
				type: RequestType.image,
				onlyAll: true,
				hasAll: true,
			);

			if (paths.isNotEmpty) {
				_primaryAssetPath = paths.first;
				await _loadNextAssetsPage(reset: true);
			}

			if (!mounted) return;
			setState(() {
				_isLoading = false;
				_permissionDenied = false;
				_pluginUnavailable = false;
			});
		} on MissingPluginException {
			if (!mounted) return;
			setState(() {
				_isLoading = false;
				_pluginUnavailable = true;
				_permissionDenied = false;
			});
		} catch (_) {
			if (!mounted) return;
			setState(() {
				_isLoading = false;
				_pluginUnavailable = true;
				_permissionDenied = false;
			});
		}
	}

	Future<void> _loadNextAssetsPage({bool reset = false}) async {
		final path = _primaryAssetPath;
		if (path == null) {
			return;
		}

		if (_isLoadingMoreAssets) {
			return;
		}

		if (!reset && !_hasMoreAssets) {
			return;
		}

		_isLoadingMoreAssets = true;

		if (reset) {
			_loadedPage = 0;
			_hasMoreAssets = true;
			_assets.clear();
			_thumbnailFutures.clear();
		}

		try {
			final loaded = await path.getAssetListPaged(
				page: _loadedPage,
				size: _assetsPageSize,
			);

			if (loaded.isNotEmpty) {
				final existingIds = _assets.map((item) => item.id).toSet();
				for (final item in loaded) {
					if (existingIds.add(item.id)) {
						_assets.add(item);
					}
				}

				for (final asset in loaded.take(24)) {
					_thumbnailFutureFor(asset);
				}
			}

			_hasMoreAssets = loaded.length >= _assetsPageSize;
			if (_hasMoreAssets) {
				_loadedPage += 1;
			}

			if (_assets.isNotEmpty) {
				AppImagePicker._cachedRecentAssets = List<AssetEntity>.from(
					_assets.take(100),
				);
			}

			if (mounted) {
				setState(() {});
			}
		} finally {
			_isLoadingMoreAssets = false;
		}
	}

	Future<void> _openFullScreenCamera() async {
		final file = await Navigator.of(context, rootNavigator: true).push<XFile>(
			PageRouteBuilder<XFile>(
				fullscreenDialog: true,
				opaque: true,
				maintainState: false,
				transitionDuration: Duration.zero,
				reverseTransitionDuration: Duration.zero,
				pageBuilder: (_, __, ___) => const _FullScreenCameraPage(),
				transitionsBuilder: (_, __, ___, child) => child,
			),
		);
		if (file != null && mounted) {
			if (_selectedItems.length >= widget.remainingSlots) return;
			setState(() {
				_selectedItems.insert(0, _SelItem.captured(file, 0));
				_reassignBadges();
			});
		}
	}

	void _showLongPressPreview(Widget image) {
		_previewOverlay?.remove();
		_previewOverlay = OverlayEntry(
			builder: (_) => Positioned.fill(
				child: ColoredBox(
					color: Colors.black87,
					child: Center(
						child: Padding(
							padding: const EdgeInsets.all(24),
							child: image,
						),
					),
				),
			),
		);
		Overlay.of(context, rootOverlay: true).insert(_previewOverlay!);
	}

	void _hideLongPressPreview() {
		_previewOverlay?.remove();
		_previewOverlay = null;
	}

	void _reassignBadges() {
		final n = _selectedItems.length;
		for (var i = 0; i < n; i++) {
			_selectedItems[i] = _selectedItems[i].withBadge(n - i);
		}
	}

	void _toggleSelect(AssetEntity asset) {
		final existingIndex = _selectedItems.indexWhere((i) => i.galleryAsset?.id == asset.id);
		if (existingIndex >= 0) {
			setState(() {
				_selectedItems.removeAt(existingIndex);
				_reassignBadges();
			});
			return;
		}

		if (_selectedItems.length >= widget.remainingSlots) return;

		setState(() {
			_selectedItems.insert(0, _SelItem.gallery(asset, 0));
			_reassignBadges();
		});
	}

	Future<Uint8List?> _thumbnailFutureFor(AssetEntity asset) {
		return _thumbnailFutures.putIfAbsent(
			asset.id,
			() => asset.thumbnailDataWithSize(const ThumbnailSize(200, 200)),
		);
	}

	@override
	Widget build(BuildContext context) {
		_sheetHeight ??= MediaQuery.sizeOf(context).height * 0.82;
		final maxHeight = _sheetHeight!;

		return SizedBox(
			height: maxHeight,
			child: Column(
				children: [
					const SizedBox(height: 8),
					Container(
						width: 44,
						height: 4,
						decoration: BoxDecoration(
							color: const Color(0xFFD3DFEC),
							borderRadius: BorderRadius.circular(999),
						),
					),
					const SizedBox(height: 10),
					Padding(
						padding: const EdgeInsets.fromLTRB(12, 0, 8, 8),
						child: Row(
							children: [
								Text(
									AppLocalizations.of(context)!.pickerGalleryTitle,
									style: AdaptiveFonts.soraLike(
										color: const Color(0xFF1E3552),
										fontSize: 17,
										fontWeight: FontWeight.w700,
									),
								),
								const Spacer(),
								TextButton(
									onPressed: (_selectedItems.isEmpty)
											? null
											: () {
													Navigator.of(context).pop(
														_MediaPickerResult(
															openCamera: false,
															selectedAssets: _selectedItems.where((i) => i.galleryAsset != null).map((i) => i.galleryAsset!).toList(),
															capturedFiles: _selectedItems.where((i) => i.capturedFile != null).map((i) => i.capturedFile!).toList(),
															caption: _captionController.text.trim(),
														),
													);
												},
									style: TextButton.styleFrom(
										foregroundColor: const Color(0xFF2E6DA4),
										disabledForegroundColor: const Color(0xFFBACEDE),
									),
									child: Text(
										(_selectedItems.isEmpty)
												? AppLocalizations.of(context)!.pickerDone
												: '${AppLocalizations.of(context)!.pickerDone} (${_selectedItems.length}/${widget.totalLimit})',
										style: AdaptiveFonts.soraLike(
											fontWeight: FontWeight.w700,
											fontSize: 15,
										),
									),
								),
							],
						),
					),
							if (widget.showCaptionField)
								Padding(
									padding: const EdgeInsets.fromLTRB(12, 0, 12, 10),
									child: TextField(
										controller: _captionController,
										maxLength: 120,
										textInputAction: TextInputAction.done,
																					style: AdaptiveFonts.soraLike(
												color: const Color(0xFF1E3552),
												fontSize: 14,
												fontWeight: FontWeight.w500,
											),
											decoration: InputDecoration(
												counterStyle: AdaptiveFonts.soraLike(
													color: const Color(0xFF8FA5BB),
													fontSize: 11,
												),
												hintText: AppLocalizations.of(context)!.pickerCaptionHint,
												hintStyle: AdaptiveFonts.soraLike(
													color: const Color(0xFF8FA5BB),
													fontSize: 14,
												),
												filled: true,
												fillColor: const Color(0xFFE8EDF5),
												contentPadding: const EdgeInsets.symmetric(
													horizontal: 14,
													vertical: 10,
												),
												border: OutlineInputBorder(
													borderRadius: BorderRadius.circular(12),
													borderSide: const BorderSide(color: Color(0xFFD8E2ED)),
												),
												enabledBorder: OutlineInputBorder(
													borderRadius: BorderRadius.circular(12),
													borderSide: const BorderSide(color: Color(0xFFD8E2ED)),
												),
												focusedBorder: OutlineInputBorder(
													borderRadius: BorderRadius.circular(12),
													borderSide: const BorderSide(color: Color(0xFF2E6DA4), width: 1.5),
												),
											),
										),
									),
					Expanded(
						child: _buildContent(),
					),
				],
			),
		);
	}

	Widget _buildContent() {
		if (_isLoading && _assets.isEmpty) {
			return _buildLoadingGrid();
		}

		if (_pluginUnavailable) {
			return Center(
				child: Padding(
					padding: const EdgeInsets.symmetric(horizontal: 32),
					child: Column(
						mainAxisSize: MainAxisSize.min,
						children: [
							Container(
								width: 64,
								height: 64,
								decoration: const BoxDecoration(
									shape: BoxShape.circle,
									color: Color(0xFFDDE8F5),
								),
								child: const Icon(Icons.broken_image_outlined, size: 28, color: Color(0xFF2E6DA4)),
							),
							const SizedBox(height: 16),
							Text(
								AppLocalizations.of(context)!.pickerUnavailableMessage,
								textAlign: TextAlign.center,
								style: AdaptiveFonts.soraLike(
									color: const Color(0xFF60778F),
									fontSize: 14,
								),
							),
							const SizedBox(height: 20),
							Wrap(
								spacing: 10,
								runSpacing: 10,
								children: [
									FilledButton.icon(
										onPressed: () {
											Navigator.of(context).pop(
												_MediaPickerResult(
													openCamera: true,
													caption: _captionController.text.trim(),
												),
											);
										},
										style: FilledButton.styleFrom(
											backgroundColor: const Color(0xFF2E6DA4),
											shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
										),
										icon: const Icon(Icons.camera_alt_outlined),
										label: Text(AppLocalizations.of(context)!.pickerCamera, style: AdaptiveFonts.soraLike(fontWeight: FontWeight.w600)),
									),
									FilledButton.icon(
										onPressed: () {
											Navigator.of(context).pop(
													_MediaPickerResult(
													openCamera: false,
													openSystemGallery: true,
														caption: _captionController.text.trim(),
												),
											);
										},
										style: FilledButton.styleFrom(
											backgroundColor: const Color(0xFFDDE8F5),
											foregroundColor: const Color(0xFF2E6DA4),
											shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
										),
										icon: const Icon(Icons.photo_library_outlined),
										label: Text(AppLocalizations.of(context)!.pickerSystemGallery, style: AdaptiveFonts.soraLike(fontWeight: FontWeight.w600)),
									),
								],
							),
						],
					),
				),
			);
		}

		if (_permissionDenied) {
			return Center(
				child: Padding(
					padding: const EdgeInsets.symmetric(horizontal: 32),
					child: Column(
						mainAxisSize: MainAxisSize.min,
						children: [
							Container(
								width: 64,
								height: 64,
								decoration: const BoxDecoration(
									shape: BoxShape.circle,
									color: Color(0xFFDDE8F5),
								),
								child: const Icon(Icons.photo_library_outlined, size: 28, color: Color(0xFF2E6DA4)),
							),
							const SizedBox(height: 16),
							Text(
								AppLocalizations.of(context)!.pickerPermissionMessage,
								textAlign: TextAlign.center,
								style: AdaptiveFonts.soraLike(
									color: const Color(0xFF60778F),
									fontSize: 14,
								),
							),
							const SizedBox(height: 20),
							SizedBox(
								width: double.infinity,
								child: FilledButton.icon(
									onPressed: _retryLoadAssets,
									style: FilledButton.styleFrom(
										backgroundColor: const Color(0xFF2E6DA4),
										shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
									),
									icon: const Icon(Icons.lock_open_rounded),
									label: Text(AppLocalizations.of(context)!.pickerGrantPermission, style: AdaptiveFonts.soraLike(fontWeight: FontWeight.w600)),
								),
							),
							const SizedBox(height: 10),
							TextButton(
								onPressed: () => PhotoManager.openSetting(),
								style: TextButton.styleFrom(foregroundColor: const Color(0xFF2E6DA4)),
								child: Text(
									AppLocalizations.of(context)!.pickerOpenSettings,
									style: AdaptiveFonts.soraLike(fontWeight: FontWeight.w500),
								),
							),
						],
					),
				),
			);
		}

		final selCount = _selectedItems.length;
		
		final unselected = _assets.where((a) => !_selectedItems.any((i) => i.galleryAsset?.id == a.id)).toList();
		final totalCount = 1 + selCount + unselected.length;

		return GridView.builder(
			controller: _gridScrollController,
			cacheExtent: 840,
			padding: const EdgeInsets.fromLTRB(3, 0, 3, 8),
			itemCount: totalCount,
			gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
				crossAxisCount: 3,
				mainAxisSpacing: 3,
				crossAxisSpacing: 3,
			),
			itemBuilder: (context, index) {
				// ── Camera tile ────────────────────────────────────────
				if (index == 0) {
					return ClipRRect(
						borderRadius: BorderRadius.circular(6),
						child: InkWell(
							onTap: _openFullScreenCamera,
							child: _buildCameraTile(),
						),
					);
				}

				// ── Selected tiles (camera + gallery, unified, newest first) ──
				if (index <= selCount) {
					final item = _selectedItems[index - 1];
					if (item.capturedFile != null) {
						final captureImage = Image.file(File(item.capturedFile!.path), fit: BoxFit.cover);
						return GestureDetector(
							onTap: () => setState(() { _selectedItems.removeAt(index - 1); _reassignBadges(); }),
							onLongPressStart: (_) => _showLongPressPreview(captureImage),
							onLongPressEnd: (_) => _hideLongPressPreview(),
							onLongPressCancel: _hideLongPressPreview,
							child: ClipRRect(
								borderRadius: BorderRadius.circular(6),
								child: Stack(
									fit: StackFit.expand,
									children: [
										captureImage,
										Container(color: const Color(0x502E6DA4)),
										Positioned(
											top: 7, right: 7,
											child: _buildBadge('${item.badge}'),
										),
									],
								),
							),
						);
					}
					final asset = item.galleryAsset!;
					return GestureDetector(
						onTap: () => _toggleSelect(asset),
						onLongPressStart: (_) => _showLongPressPreview(
							FutureBuilder<Uint8List?>(
								future: _thumbnailFutureFor(asset),
								builder: (_, s) => s.data != null
										? Image.memory(s.data!, fit: BoxFit.contain)
										: const SizedBox.shrink(),
							),
						),
						onLongPressEnd: (_) => _hideLongPressPreview(),
						onLongPressCancel: _hideLongPressPreview,
						child: ClipRRect(
							borderRadius: BorderRadius.circular(6),
							child: Stack(
								fit: StackFit.expand,
								children: [
									FutureBuilder<Uint8List?>(
										future: _thumbnailFutureFor(asset),
										builder: (_, snapshot) {
											final data = snapshot.data;
											if (data == null) return Container(color: const Color(0xFFE4EBF3));
											return Image.memory(data, fit: BoxFit.cover);
										},
									),
									Container(color: const Color(0x502E6DA4)),
									Positioned(
										top: 7, right: 7,
										child: _buildBadge('${item.badge}'),
									),
								],
							),
						),
					);
				}

				// ── Unselected gallery tiles ────────────────────────────
				final unselIdx = index - 1 - selCount;
				final asset = unselected[unselIdx];
				return GestureDetector(
					onTap: () => _toggleSelect(asset),
					onLongPressStart: (_) => _showLongPressPreview(
						FutureBuilder<Uint8List?>(
							future: _thumbnailFutureFor(asset),
							builder: (_, s) => s.data != null
									? Image.memory(s.data!, fit: BoxFit.contain)
									: const SizedBox.shrink(),
						),
					),
					onLongPressEnd: (_) => _hideLongPressPreview(),
					onLongPressCancel: _hideLongPressPreview,
					child: ClipRRect(
						borderRadius: BorderRadius.circular(6),
						child: Stack(
							fit: StackFit.expand,
							children: [
								FutureBuilder<Uint8List?>(
									future: _thumbnailFutureFor(asset),
									builder: (_, snapshot) {
										final data = snapshot.data;
										if (data == null) return Container(color: const Color(0xFFE4EBF3));
										return Image.memory(data, fit: BoxFit.cover);
									},
								),
							],
						),
					),
				);
			},
		);
	}
	Widget _buildLoadingGrid() {
		return GridView.builder(
			padding: const EdgeInsets.fromLTRB(3, 0, 3, 8),
			itemCount: 10,
			gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
				crossAxisCount: 3,
				mainAxisSpacing: 3,
				crossAxisSpacing: 3,
			),
			itemBuilder: (context, index) {
				if (index == 0) {
					return ClipRRect(
						borderRadius: BorderRadius.circular(6),
						child: _buildCameraTile(),
					);
				}

				return ClipRRect(
					borderRadius: BorderRadius.circular(6),
					child: Container(
						color: const Color(0xFFE4EBF3),
						child: const Center(
							child: SizedBox(
								width: 18,
								height: 18,
								child: CircularProgressIndicator(
									strokeWidth: 2,
									color: Color(0xFFB0C4D8),
								),
							),
						),
					),
				);
			},
		);
	}

	Widget _buildBadge(String text) {
		return Container(
			width: 24,
			height: 24,
			decoration: const BoxDecoration(
				color: Color(0xFF2E6DA4),
				shape: BoxShape.circle,
			),
			alignment: Alignment.center,
			child: Text(
				text,
				style: const TextStyle(
					color: Colors.white,
					fontSize: 11,
					fontWeight: FontWeight.w700,
				),
			),
		);
	}

	Widget _buildCameraTile() {
		if (_cameraReady && _cameraController != null) {
			return Stack(
				fit: StackFit.expand,
				children: [
					FittedBox(
						fit: BoxFit.cover,
						clipBehavior: Clip.hardEdge,
						child: SizedBox(
							width: _cameraController!.value.previewSize?.height ?? 120,
							height: _cameraController!.value.previewSize?.width ?? 120,
							child: CameraPreview(_cameraController!),
						),
					),
					Container(color: Colors.black.withValues(alpha: 0.2)),
					Align(
						alignment: Alignment.topLeft,
						child: Padding(
							padding: const EdgeInsets.all(4),
							child: Material(
								color: Colors.black.withValues(alpha: 0.35),
								borderRadius: BorderRadius.circular(999),
								child: InkWell(
									borderRadius: BorderRadius.circular(999),
									onTap: _switchCamera,
									child: const Padding(
										padding: EdgeInsets.all(6),
										child: Icon(
											Icons.cameraswitch_outlined,
											color: Colors.white,
											size: 14,
										),
									),
								),
							),
						),
					),
					const Align(
						alignment: Alignment.center,
						child: Icon(Icons.radio_button_unchecked, color: Colors.white, size: 26),
					),
					Align(
						alignment: Alignment.bottomCenter,
						child: Padding(
							padding: const EdgeInsets.only(bottom: 6),
							child: ClipRRect(
								borderRadius: BorderRadius.circular(8),
								child: BackdropFilter(
									filter: ui.ImageFilter.blur(sigmaX: 6, sigmaY: 6),
									child: Container(
										padding: const EdgeInsets.symmetric(
											horizontal: 8,
											vertical: 3,
										),
										color: Colors.black.withValues(alpha: 0.25),
										child: const Text(
											'Camera',
											style: TextStyle(
												color: Colors.white,
												fontSize: 11,
												fontWeight: FontWeight.w600,
											),
										),
									),
								),
							),
						),
					),
				],
			);
		}

		return Container(
			color: const Color(0xFF1E3552),
			child: Column(
				mainAxisAlignment: MainAxisAlignment.center,
				children: [
					Icon(
						_cameraInitFailed ? Icons.camera_alt_outlined : Icons.camera_alt_rounded,
						color: Colors.white.withValues(alpha: 0.8),
						size: 28,
					),
				],
			),
		);
	}
}

class _FullScreenCameraPage extends StatefulWidget {
	const _FullScreenCameraPage();

	@override
	State<_FullScreenCameraPage> createState() => _FullScreenCameraPageState();
}

class _FullScreenCameraPageState extends State<_FullScreenCameraPage> {
	CameraController? _controller;
	bool _ready = false;
	bool _taking = false;
	bool _disposed = false;
	List<CameraDescription> _cameras = [];
	int _activeIndex = 0;

	/// Safely disposes [ctrl] swallowing the known CameraX crash:
	/// "releaseFlutterSurfaceTexture() cannot be called if the
	///  flutterSurfaceProducer has not yet been initialized."
	static void _safeDispose(CameraController ctrl) {
		// runZonedGuarded catches zone-level errors from fire-and-forget Futures
		// (platform channel errors from camera_android_camerax that escape the
		// async call chain before we can await them).
		runZonedGuarded(() => ctrl.dispose(), (_, __) {});
	}

	@override
	void initState() {
		super.initState();
		_init();
	}

	Future<void> _init() async {
		try {
			final cameras = await AppImagePicker._getCameras();
			if (cameras.isEmpty || !mounted || _disposed) return;
			_cameras = cameras;
			final backIdx = cameras.indexWhere(
				(c) => c.lensDirection == CameraLensDirection.back,
			);
			if (backIdx >= 0) _activeIndex = backIdx;
			await _startController(_cameras[_activeIndex]);
		} catch (_) {}
	}

	Future<void> _startController(CameraDescription cam) async {
		if (_disposed) return;
		final prev = _controller;
		final ctrl = CameraController(cam, ResolutionPreset.high, enableAudio: false);
		try {
			await ctrl.initialize();
		} catch (_) {
			_safeDispose(ctrl);
			return;
		}
		if (!mounted || _disposed) {
			_safeDispose(ctrl);
			return;
		}
		if (prev != null) _safeDispose(prev);
		setState(() {
			_controller = ctrl;
			_ready = true;
		});
	}

	Future<void> _switchCamera() async {
		if (_cameras.length < 2) return;
		setState(() => _ready = false);
		_activeIndex = (_activeIndex + 1) % _cameras.length;
		await _startController(_cameras[_activeIndex]);
	}

	Future<void> _capture() async {
		if (!_ready || _taking || _controller == null) return;
		setState(() => _taking = true);
		try {
			final file = await _controller!.takePicture();
			if (mounted) Navigator.of(context).pop(file);
		} catch (_) {
			if (mounted) setState(() => _taking = false);
		}
	}

	@override
	void dispose() {
		_disposed = true;
		final ctrl = _controller;
		_controller = null;
		if (ctrl != null) _safeDispose(ctrl);
		super.dispose();
	}

@override
Widget build(BuildContext context) {
final padding = MediaQuery.of(context).padding;
return Scaffold(
backgroundColor: Colors.black,
body: Stack(
fit: StackFit.expand,
children: [
if (_ready && _controller != null)
FittedBox(
fit: BoxFit.cover,
clipBehavior: Clip.hardEdge,
child: SizedBox(
width: _controller!.value.previewSize?.height ?? 300,
height: _controller!.value.previewSize?.width ?? 400,
child: CameraPreview(_controller!),
),
)
else
const ColoredBox(color: Colors.black),
// Close
Positioned(
top: padding.top + 8,
left: 12,
child: IconButton(
onPressed: () => Navigator.of(context).pop(),
icon: const Icon(Icons.close, color: Colors.white, size: 28),
),
),
// Switch camera
if (_cameras.length > 1)
Positioned(
top: padding.top + 8,
right: 12,
child: IconButton(
onPressed: _ready ? _switchCamera : null,
icon: const Icon(Icons.cameraswitch_outlined, color: Colors.white, size: 28),
),
),
// Capture button
Positioned(
bottom: padding.bottom + 40,
left: 0,
right: 0,
child: Center(
child: GestureDetector(
onTap: _taking ? null : _capture,
child: Container(
width: 72,
height: 72,
decoration: BoxDecoration(
shape: BoxShape.circle,
border: Border.all(color: Colors.white, width: 4),
color: _taking
? Colors.white.withValues(alpha: 0.5)
: Colors.white.withValues(alpha: 0.15),
),
child: _taking
? const Center(
child: SizedBox(
width: 28,
height: 28,
child: CircularProgressIndicator(
color: Colors.white,
strokeWidth: 3,
),
),
)
: null,
),
),
),
),
],
),
);
}
}