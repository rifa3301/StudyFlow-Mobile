import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:maplibre_gl/maplibre_gl.dart';

import 'api_service.dart';
import 'core/theme/app_colors.dart';

class StudyPlacesPage extends StatefulWidget {
  final String token;

  const StudyPlacesPage({
    super.key,
    required this.token,
  });

  @override
  State<StudyPlacesPage> createState() => _StudyPlacesPageState();
}

class _StudyPlacesPageState extends State<StudyPlacesPage> {
  static const String _mapStyle =
      'https://tiles.openfreemap.org/styles/liberty';

  static const LatLng _initialLocation = LatLng(
    22.3569,
    91.7832,
  );

  MapLibreMapController? _mapController;

  final TextEditingController _searchController =
  TextEditingController();

  List<Map<String, dynamic>> _studyPlaces = [];
  List<Map<String, dynamic>> _searchResults = [];

  bool _isLoading = true;
  bool _mapReady = false;
  bool _isSearching = false;
  bool _showSearchResults = false;

  String? _errorMessage;
  String? _searchError;

  DateTime? _lastSearchTime;

  @override
  void initState() {
    super.initState();
    _loadStudyPlaces();
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  // ==========================================
  // LOAD SAVED STUDY PLACES
  // ==========================================

  Future<void> _loadStudyPlaces() async {
    if (!mounted) return;

    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    try {
      final places = await ApiService.getStudyPlaces(
        token: widget.token,
      );

      if (!mounted) return;

      setState(() {
        _studyPlaces = places;
        _isLoading = false;
      });

      if (_mapReady) {
        await _addMarkers();
      }
    } catch (error) {
      if (!mounted) return;

      setState(() {
        _errorMessage = error.toString();
        _isLoading = false;
      });
    }
  }

  // ==========================================
  // MAP INITIALIZATION
  // ==========================================

  void _onMapCreated(MapLibreMapController controller) {
    _mapController = controller;

    controller.onCircleTapped.add(_onCircleTapped);
  }

  Future<void> _onStyleLoaded() async {
    _mapReady = true;

    if (!_isLoading && _errorMessage == null) {
      await _addMarkers();
    }
  }

  // ==========================================
  // ADD RED CIRCLE MARKERS
  // ==========================================

  Future<void> _addMarkers() async {
    final controller = _mapController;

    if (controller == null || !_mapReady || !mounted) {
      return;
    }

    try {
      await controller.clearCircles();

      for (final place in _studyPlaces) {
        final latitude = double.tryParse(
          place['latitude']?.toString() ?? '',
        );

        final longitude = double.tryParse(
          place['longitude']?.toString() ?? '',
        );

        if (latitude == null || longitude == null) {
          continue;
        }

        await controller.addCircle(
          CircleOptions(
            geometry: LatLng(latitude, longitude),
            circleRadius: 14,
            circleColor: '#E53935',
            circleOpacity: 1,
            circleStrokeColor: '#FFFFFF',
            circleStrokeWidth: 3,
          ),
          {
            'placeId': place['place_id'].toString(),
            'name': place['name'] ?? 'Study Place',
            'address':
            place['address'] ?? 'Address unavailable',
          },
        );
      }
    } catch (error) {
      debugPrint('Marker loading error: $error');
    }
  }

  // ==========================================
  // MARKER TAP
  // ==========================================

  void _onCircleTapped(Circle circle) {
    final data = circle.data;

    if (data == null || !mounted) return;

    final name = data['name']?.toString() ?? 'Study Place';

    final address =
        data['address']?.toString() ?? 'Address unavailable';

    showModalBottomSheet(
      context: context,
      backgroundColor: AppColors.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(
          top: Radius.circular(22),
        ),
      ),
      builder: (context) {
        return Padding(
          padding: const EdgeInsets.fromLTRB(24, 24, 24, 32),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  const Icon(
                    Icons.location_on_rounded,
                    color: Colors.red,
                    size: 26,
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      name,
                      style: const TextStyle(
                        color: AppColors.textPrimary,
                        fontSize: 18,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              Text(
                address,
                style: const TextStyle(
                  color: AppColors.textSecondary,
                  fontSize: 14,
                  height: 1.5,
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  // ==========================================
  // SEARCH PLACES IN BANGLADESH
  // ==========================================

  Future<void> _searchPlaces() async {
    final query = _searchController.text.trim();

    if (query.isEmpty || _isSearching) return;

    FocusScope.of(context).unfocus();

    setState(() {
      _isSearching = true;
      _searchError = null;
      _searchResults = [];
      _showSearchResults = true;
    });

    try {
      // Respect Nominatim's one-request-per-second policy.
      if (_lastSearchTime != null) {
        final elapsed =
        DateTime.now().difference(_lastSearchTime!);

        if (elapsed < const Duration(seconds: 1)) {
          await Future.delayed(
            const Duration(seconds: 1) - elapsed,
          );
        }
      }

      final uri = Uri.https(
        'nominatim.openstreetmap.org',
        '/search',
        {
          'q': query,
          'format': 'jsonv2',
          'countrycodes': 'bd',
          'addressdetails': '1',
          'limit': '6',
        },
      );

      final response = await http
          .get(
        uri,
        headers: {
          'User-Agent':
          'StudyFlow/1.0 (Flutter student project)',
        },
      )
          .timeout(const Duration(seconds: 15));

      _lastSearchTime = DateTime.now();

      if (response.statusCode != 200) {
        throw Exception('Place search service is unavailable.');
      }

      final List<dynamic> results =
      jsonDecode(response.body);

      if (!mounted) return;

      setState(() {
        _searchResults = results
            .map(
              (result) => Map<String, dynamic>.from(result),
        )
            .toList();

        _isSearching = false;
      });
    } catch (error) {
      if (!mounted) return;

      setState(() {
        _isSearching = false;
        _searchError = 'Could not search for places. '
            'Please check your internet connection and try again.';
      });
    }
  }

  // ==========================================
  // SELECT A SEARCH RESULT
  // ==========================================

  Future<void> _selectSearchResult(
      Map<String, dynamic> result,
      ) async {
    final latitude = double.tryParse(
      result['lat']?.toString() ?? '',
    );

    final longitude = double.tryParse(
      result['lon']?.toString() ?? '',
    );

    if (latitude == null || longitude == null) return;

    final controller = _mapController;

    if (controller == null) return;

    await controller.animateCamera(
      CameraUpdate.newLatLngZoom(
        LatLng(latitude, longitude),
        15,
      ),
    );

    if (!mounted) return;

    setState(() {
      _showSearchResults = false;
    });

    FocusScope.of(context).unfocus();
  }

  // ==========================================
  // SEARCH BAR AND RESULTS
  // ==========================================

  Widget _buildSearchPanel() {
    return Container(
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.13),
            blurRadius: 14,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 6, 8, 6),
            child: Row(
              children: [
                const Icon(
                  Icons.search_rounded,
                  color: AppColors.textSecondary,
                  size: 23,
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: TextField(
                    controller: _searchController,
                    textInputAction: TextInputAction.search,
                    onSubmitted: (_) => _searchPlaces(),
                    style: const TextStyle(
                      color: AppColors.textPrimary,
                      fontSize: 14,
                    ),
                    decoration: const InputDecoration(
                      hintText: 'Search places in Bangladesh',
                      hintStyle: TextStyle(
                        color: AppColors.textSecondary,
                        fontSize: 13,
                      ),
                      border: InputBorder.none,
                    ),
                  ),
                ),
                IconButton(
                  onPressed:
                  _isSearching ? null : _searchPlaces,
                  tooltip: 'Search',
                  icon: _isSearching
                      ? const SizedBox(
                    width: 20,
                    height: 20,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                    ),
                  )
                      : const Icon(
                    Icons.arrow_forward_rounded,
                    color: AppColors.primary,
                  ),
                ),
              ],
            ),
          ),

          if (_showSearchResults) ...[
            const Divider(height: 1),

            if (_searchError != null)
              Padding(
                padding: const EdgeInsets.all(16),
                child: Text(
                  _searchError!,
                  style: const TextStyle(
                    color: Colors.redAccent,
                    fontSize: 13,
                  ),
                ),
              )
            else if (!_isSearching &&
                _searchResults.isEmpty)
              const Padding(
                padding: EdgeInsets.all(16),
                child: Text(
                  'No places found. Try another search.',
                  style: TextStyle(
                    color: AppColors.textSecondary,
                    fontSize: 13,
                  ),
                ),
              )
            else
              ..._searchResults.map((result) {
                final name =
                result['name']?.toString().trim();

                final displayName =
                    result['display_name']?.toString() ??
                        'Unknown location';

                return ListTile(
                  dense: true,
                  leading: const Icon(
                    Icons.location_on_outlined,
                    color: Colors.red,
                  ),
                  title: Text(
                    name == null || name.isEmpty
                        ? displayName
                        : name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: AppColors.textPrimary,
                      fontWeight: FontWeight.w600,
                      fontSize: 13,
                    ),
                  ),
                  subtitle: Text(
                    displayName,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: AppColors.textSecondary,
                      fontSize: 11,
                    ),
                  ),
                  onTap: () => _selectSearchResult(result),
                );
              }),
          ],
        ],
      ),
    );
  }

  // ==========================================
  // BUILD PAGE
  // ==========================================

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: AppColors.surface,
        foregroundColor: AppColors.textPrimary,
        elevation: 0,
        title: const Text(
          'Study Places',
          style: TextStyle(
            fontSize: 19,
            fontWeight: FontWeight.w700,
          ),
        ),
        actions: [
          IconButton(
            onPressed: _loadStudyPlaces,
            tooltip: 'Refresh study places',
            icon: const Icon(Icons.refresh_rounded),
          ),
        ],
      ),
      body: Stack(
        children: [
          MapLibreMap(
            styleString: _mapStyle,
            initialCameraPosition: const CameraPosition(
              target: _initialLocation,
              zoom: 12,
            ),
            onMapCreated: _onMapCreated,
            onStyleLoadedCallback: _onStyleLoaded,
            compassEnabled: true,
            attributionEnabled: true,
            rotateGesturesEnabled: false,
            zoomGesturesEnabled: true,
            scrollGesturesEnabled: true,
          ),

          Positioned(
            top: 12,
            left: 14,
            right: 14,
            child: _buildSearchPanel(),
          ),

          if (!_isLoading && _errorMessage == null)
            Positioned(
              bottom: 24,
              left: 16,
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 10,
                ),
                decoration: BoxDecoration(
                  color: AppColors.surface,
                  borderRadius: BorderRadius.circular(12),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: 0.10),
                      blurRadius: 8,
                    ),
                  ],
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      width: 12,
                      height: 12,
                      decoration: const BoxDecoration(
                        color: Color(0xFFE53935),
                        shape: BoxShape.circle,
                      ),
                    ),
                    const SizedBox(width: 9),
                    Text(
                      '${_studyPlaces.length} saved study places',
                      style: const TextStyle(
                        color: AppColors.textPrimary,
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              ),
            ),

          if (_isLoading)
            const Center(
              child: CircularProgressIndicator(),
            ),

          if (!_isLoading && _errorMessage != null)
            Center(
              child: Container(
                margin: const EdgeInsets.all(24),
                padding: const EdgeInsets.all(20),
                decoration: BoxDecoration(
                  color: AppColors.surface,
                  borderRadius: BorderRadius.circular(16),
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(
                      Icons.error_outline_rounded,
                      color: Colors.redAccent,
                      size: 36,
                    ),
                    const SizedBox(height: 12),
                    const Text(
                      'Could not load study places',
                      style: TextStyle(
                        color: AppColors.textPrimary,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      _errorMessage!,
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        color: AppColors.textSecondary,
                        fontSize: 12,
                      ),
                    ),
                    const SizedBox(height: 14),
                    ElevatedButton(
                      onPressed: _loadStudyPlaces,
                      child: const Text('Try Again'),
                    ),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }
}