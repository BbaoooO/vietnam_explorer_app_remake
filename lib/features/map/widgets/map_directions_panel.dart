import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../models/map_route.dart';
import '../models/place_selection.dart';
import 'map_transport_bar.dart';

class MapDirectionsResult {
  const MapDirectionsResult({
    required this.start,
    required this.end,
    required this.mode,
    required this.route,
    this.waypoints = const [],
  });

  final RouteLocation start;
  final RouteLocation end;
  final MapTravelMode mode;
  final MapRoute route;
  final List<RouteLocation> waypoints;
}

class MapDirectionsPanel extends StatelessWidget {
  const MapDirectionsPanel({
    super.key,
    required this.controller,
    required this.mode,
    required this.onModeChanged,
    required this.onClose,
    required this.onStart,
    required this.onAddStop,
    required this.onOverview,
    required this.onRetry,
    required this.onRemoveStop,
    this.route,
    this.start,
    this.end,
    this.stops = const [],
    this.loading = false,
    this.starting = false,
    this.error,
    this.onSave,
    this.saved = false,
  });

  final ScrollController controller;
  final MapTravelMode mode;
  final MapRoute? route;
  final RouteLocation? start;
  final RouteLocation? end;
  final List<RouteLocation> stops;

  final bool loading;
  final bool starting;
  final bool saved;
  final String? error;

  final ValueChanged<MapTravelMode> onModeChanged;
  final ValueChanged<int> onRemoveStop;

  final VoidCallback onClose;
  final VoidCallback onStart;
  final VoidCallback onAddStop;
  final VoidCallback onOverview;
  final VoidCallback onRetry;
  final VoidCallback? onSave;

  static const green = Color(0xFF0F4C3A);
  static const teal = Color(0xFF087F8C);

  bool get isFlight => mode == MapTravelMode.flight;
  bool get isTransit => mode == MapTravelMode.transit;

  String _arrivalTime(double seconds) {
    final time = DateTime.now().add(Duration(seconds: seconds.round()));

    return '${time.hour.toString().padLeft(2, '0')}:'
        '${time.minute.toString().padLeft(2, '0')}';
  }

  Future<void> _openUrl(BuildContext context, Uri uri) async {
    try {
      final opened = await launchUrl(uri, mode: LaunchMode.externalApplication);

      if (opened) return;
    } catch (_) {}

    if (!context.mounted) return;

    ScaffoldMessenger.of(
      context,
    ).showSnackBar(const SnackBar(content: Text('Could not open the link.')));
  }

  // ==========================
  // GOOGLE MAPS TRANSIT
  // ==========================

  Future<void> _openTransit(BuildContext context) async {
    final origin = start?.position;
    final destination = end?.position;

    if (origin == null || destination == null) return;

    final uri = Uri.https('www.google.com', '/maps/dir/', {
      'api': '1',
      'origin': '${origin.latitude},${origin.longitude}',
      'destination': '${destination.latitude},${destination.longitude}',
      'travelmode': 'transit',
    });

    await _openUrl(context, uri);
  }

  Widget _transitButton(BuildContext context) {
    return SizedBox(
      width: double.infinity,
      child: OutlinedButton.icon(
        onPressed:
            start?.position != null && end?.position != null && stops.isEmpty
            ? () => _openTransit(context)
            : null,
        icon: const Icon(Icons.open_in_new, size: 18),
        label: const Text(
          'View public transport on Google Maps',
          textAlign: TextAlign.center,
        ),
      ),
    );
  }

  // ==========================
  // TRANSIT RESULT
  // ==========================

  IconData _stepIcon(String instruction) {
    final text = instruction.toLowerCase();

    if (text.startsWith('take metro') || text.startsWith('take light rail')) {
      return Icons.subway;
    }

    if (text.startsWith('take train')) {
      return Icons.train;
    }

    if (text.startsWith('take tram')) {
      return Icons.tram;
    }

    if (text.startsWith('take')) {
      return Icons.directions_bus;
    }

    return Icons.directions_walk;
  }

  Widget _transitStep(MapRouteStep step) {
    final isRide = step.instruction.toLowerCase().startsWith('take');

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          CircleAvatar(
            backgroundColor: const Color(0xFFDDF1E8),
            child: Icon(_stepIcon(step.instruction), color: green, size: 20),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  step.instruction,
                  style: TextStyle(
                    fontSize: 14,
                    height: 1.5,
                    fontWeight: isRide ? FontWeight.w600 : FontWeight.normal,
                  ),
                ),
                const SizedBox(height: 5),
                Text(
                  '${step.distanceText} · ${step.durationText}',
                  style: const TextStyle(fontSize: 12, color: Colors.black54),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _transitDetails(BuildContext context, MapRoute currentRoute) {
    final rideSteps = currentRoute.steps.where(
      (step) => step.instruction.toLowerCase().startsWith('take'),
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          currentRoute.durationText,
          style: const TextStyle(
            fontSize: 28,
            fontWeight: FontWeight.bold,
            color: green,
          ),
        ),
        const Text(
          'Estimated travel time · Waiting time excluded',
          style: TextStyle(fontSize: 13, color: Colors.black54),
        ),
        const SizedBox(height: 5),
        Text(currentRoute.distanceText),
        const SizedBox(height: 16),
        Container(
          width: double.infinity,
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: const Color(0xFFF0F6F3),
            borderRadius: BorderRadius.circular(14),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Direct public transport route',
                style: TextStyle(fontWeight: FontWeight.bold, color: green),
              ),
              const SizedBox(height: 12),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  const Icon(Icons.directions_walk, size: 19),
                  const Icon(Icons.chevron_right, size: 15),
                  for (final step in rideSteps)
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 5,
                      ),
                      decoration: BoxDecoration(
                        color: teal,
                        borderRadius: BorderRadius.circular(6),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            _stepIcon(step.instruction),
                            color: Colors.white,
                            size: 17,
                          ),
                          const SizedBox(width: 6),
                          Text(
                            step.instruction
                                .split('\n')
                                .first
                                .replaceFirst('Take ', ''),
                            style: const TextStyle(
                              color: Colors.white,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ],
                      ),
                    ),
                  const Icon(Icons.chevron_right, size: 15),
                  const Icon(Icons.directions_walk, size: 19),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 18),
        const Text(
          'Journey details',
          style: TextStyle(fontSize: 17, fontWeight: FontWeight.bold),
        ),
        const SizedBox(height: 8),
        for (final step in currentRoute.steps) _transitStep(step),
        const SizedBox(height: 12),
        SizedBox(
          width: double.infinity,
          child: FilledButton.icon(
            style: FilledButton.styleFrom(backgroundColor: teal),
            onPressed: onOverview,
            icon: const Icon(Icons.map_outlined),
            label: const Text('View on map'),
          ),
        ),
        const SizedBox(height: 8),
        _transitButton(context),
        const SizedBox(height: 12),
        const Text(
          'Route information is based on OpenStreetMap. '
          'Travel times are estimates. Live schedules, '
          'service availability and fares are not verified.',
          style: TextStyle(fontSize: 12, color: Colors.black54, height: 1.4),
        ),
      ],
    );
  }

  Widget _transitUnavailable(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Row(
          children: [
            Icon(Icons.directions_bus_outlined, color: green, size: 30),
            SizedBox(width: 12),
            Expanded(
              child: Text(
                'Public transport',
                style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        Text(
          error ?? 'Choose a starting point and destination.',
          style: const TextStyle(color: Colors.black54, height: 1.5),
        ),
        const SizedBox(height: 10),
        const Text(
          'Only mapped direct routes are supported. '
          'Check Google Maps for more options.',
          style: TextStyle(fontSize: 13, color: Colors.black54),
        ),
        const SizedBox(height: 16),
        _transitButton(context),
        Center(
          child: TextButton.icon(
            onPressed: onRetry,
            icon: const Icon(Icons.refresh),
            label: const Text('Try again'),
          ),
        ),
      ],
    );
  }

  // ==========================
  // FLIGHT
  // ==========================

  Future<void> _openFlights(BuildContext context, FlightJourney flight) async {
    final uri = Uri.https('www.google.com', '/travel/flights', {
      'q':
          'Flights from ${flight.departure.code} '
          'to ${flight.arrival.code}',
      'hl': 'en',
    });

    await _openUrl(context, uri);
  }

  String _cityName(FlightAirport airport) {
    return switch (airport.code) {
      'SGN' => 'Ho Chi Minh City',
      'HAN' => 'Hanoi',
      'DAD' => 'Da Nang',
      'HUI' => 'Hue',
      'CXR' => 'Nha Trang',
      'DLI' => 'Da Lat',
      'PQC' => 'Phu Quoc',
      'VCA' => 'Can Tho',
      'VCS' => 'Con Dao',
      'UIH' => 'Quy Nhon',
      'HPH' => 'Hai Phong',
      'VDO' => 'Quang Ninh',
      'VII' => 'Vinh',
      'VDH' => 'Dong Hoi',
      'THD' => 'Thanh Hoa',
      'DIN' => 'Dien Bien Phu',
      'VCL' => 'Chu Lai',
      'PXU' => 'Pleiku',
      'BMV' => 'Buon Ma Thuot',
      'TBB' => 'Tuy Hoa',
      'VKG' => 'Rach Gia',
      'CAH' => 'Ca Mau',
      _ => airport.name,
    };
  }

  Widget _airport(FlightAirport airport, {bool trailing = false}) {
    return Expanded(
      child: Column(
        crossAxisAlignment: trailing
            ? CrossAxisAlignment.end
            : CrossAxisAlignment.start,
        children: [
          Text(
            airport.code,
            style: const TextStyle(
              fontSize: 25,
              fontWeight: FontWeight.bold,
              color: green,
            ),
          ),
          Text(
            airport.name,
            textAlign: trailing ? TextAlign.end : TextAlign.start,
            style: const TextStyle(color: Colors.black54, fontSize: 13),
          ),
        ],
      ),
    );
  }

  Widget _flightDetails(BuildContext context, FlightJourney flight) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          '${_cityName(flight.departure)} — '
          '${_cityName(flight.arrival)}',
          style: const TextStyle(fontSize: 21, fontWeight: FontWeight.w600),
        ),
        const SizedBox(height: 18),
        Row(
          children: [
            _airport(flight.departure),
            const Padding(
              padding: EdgeInsets.symmetric(horizontal: 16),
              child: Icon(Icons.flight_takeoff, color: teal, size: 28),
            ),
            _airport(flight.arrival, trailing: true),
          ],
        ),
        const SizedBox(height: 18),
        Row(
          children: [
            const Expanded(child: Text('Reference direct route')),
            Text(
              formatRouteDuration(flight.flightDuration),
              style: const TextStyle(fontSize: 17, fontWeight: FontWeight.bold),
            ),
          ],
        ),
        const SizedBox(height: 8),
        Text(
          'Estimated flight distance: '
          '${formatRouteDistance(flight.flightDistance)}',
        ),
        const SizedBox(height: 20),
        SizedBox(
          width: double.infinity,
          child: FilledButton.icon(
            style: FilledButton.styleFrom(backgroundColor: teal),
            onPressed: () => _openFlights(context, flight),
            icon: const Icon(Icons.open_in_new),
            label: const Text('View flights on Google'),
          ),
        ),
        Center(
          child: TextButton.icon(
            onPressed: onOverview,
            icon: const Icon(Icons.zoom_out_map),
            label: const Text('View on map'),
          ),
        ),
        const Text(
          'Reference route and estimated flight time only. '
          'Actual schedules and availability must be checked '
          'before travelling.',
          style: TextStyle(fontSize: 12, color: Colors.black54),
        ),
        const SizedBox(height: 6),
        const Text(
          'Airport transfers and waiting time are not included.',
          style: TextStyle(fontSize: 12, color: Colors.grey),
        ),
      ],
    );
  }

  // ==========================
  // ROAD ROUTES
  // ==========================

  Widget _roadDetails(MapRoute currentRoute) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          currentRoute.durationText,
          style: const TextStyle(
            fontSize: 28,
            fontWeight: FontWeight.bold,
            color: green,
          ),
        ),
        const SizedBox(height: 4),
        Text(
          'Arrive at ${_arrivalTime(currentRoute.duration)}'
          ' · Estimated',
          style: const TextStyle(fontSize: 13, color: Colors.black54),
        ),
        const SizedBox(height: 4),
        Text(currentRoute.distanceText, style: const TextStyle(fontSize: 17)),
      ],
    );
  }

  Widget _roadActions() {
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: [
        if (mode.supportsNavigation)
          FilledButton.icon(
            style: FilledButton.styleFrom(backgroundColor: teal),
            onPressed: route != null && !loading && !starting ? onStart : null,
            icon: starting
                ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Icon(Icons.navigation),
            label: const Text('Start'),
          ),
        FilledButton.tonalIcon(
          onPressed: loading || starting || stops.length >= 4
              ? null
              : onAddStop,
          icon: const Icon(Icons.add_location_alt),
          label: const Text('Add stop'),
        ),
        if (route != null)
          OutlinedButton.icon(
            onPressed: onOverview,
            icon: const Icon(Icons.zoom_out_map),
            label: const Text('Overview'),
          ),
        if (onSave != null)
          OutlinedButton.icon(
            onPressed: onSave,
            icon: Icon(saved ? Icons.bookmark : Icons.bookmark_outline),
            label: Text(saved ? 'Saved' : 'Save'),
          ),
      ],
    );
  }

  Widget _stopList() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Divider(height: 28),
        const Text('Stops', style: TextStyle(fontWeight: FontWeight.bold)),
        for (int i = 0; i < stops.length; i++)
          ListTile(
            contentPadding: EdgeInsets.zero,
            leading: CircleAvatar(child: Text('${i + 1}')),
            title: Text(stops[i].displayName),
            trailing: IconButton(
              onPressed: loading || starting ? null : () => onRemoveStop(i),
              icon: const Icon(Icons.close),
            ),
          ),
      ],
    );
  }

  // ==========================
  // MAIN PANEL
  // ==========================

  @override
  Widget build(BuildContext context) {
    final currentRoute = route;
    final flight = currentRoute?.flightJourney;

    return Material(
      color: Colors.white,
      elevation: 8,
      borderRadius: const BorderRadius.vertical(top: Radius.circular(26)),
      clipBehavior: Clip.antiAlias,
      child: ListView(
        controller: controller,
        padding: const EdgeInsets.fromLTRB(16, 10, 16, 24),
        children: [
          Center(
            child: Container(
              width: 36,
              height: 4,
              decoration: BoxDecoration(
                color: const Color(0xFFCFD5D4),
                borderRadius: BorderRadius.circular(4),
              ),
            ),
          ),
          Row(
            children: [
              Expanded(
                child: Text(
                  mode.label,
                  style: const TextStyle(
                    fontSize: 22,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
              IconButton(onPressed: onClose, icon: const Icon(Icons.close)),
            ],
          ),
          MapTransportBar(
            selected: mode,
            onChanged: onModeChanged,
            durationText: currentRoute?.durationText,
            loading: loading,
          ),
          const SizedBox(height: 18),

          if (loading) ...[
            const LinearProgressIndicator(minHeight: 2),
            const SizedBox(height: 12),
            Text(
              isTransit
                  ? 'Searching public transport routes...'
                  : isFlight
                  ? 'Checking flight routes...'
                  : 'Calculating route...',
            ),
          ] else if (isTransit) ...[
            if (error != null || currentRoute == null)
              _transitUnavailable(context)
            else
              _transitDetails(context, currentRoute),
          ] else if (error != null) ...[
            Text(error!, style: const TextStyle(color: Colors.black54)),
            if (!isFlight)
              TextButton.icon(
                onPressed: onRetry,
                icon: const Icon(Icons.refresh),
                label: const Text('Retry'),
              ),
          ] else if (isFlight && flight != null)
            _flightDetails(context, flight)
          else if (currentRoute != null)
            _roadDetails(currentRoute)
          else
            const Text('Choose your starting point and destination.'),

          if (!isFlight && !isTransit) ...[
            const SizedBox(height: 14),
            _roadActions(),
          ],

          if (stops.isNotEmpty) _stopList(),

          if (!isFlight && currentRoute != null) ...[
            const Divider(height: 28),
            Text(
              isTransit
                  ? 'Transit data by OpenStreetMap · '
                        'Walking routes by Valhalla'
                  : 'Routing by Valhalla',
              style: const TextStyle(fontSize: 11, color: Colors.grey),
            ),
            const Text(
              '© OpenStreetMap contributors',
              style: TextStyle(fontSize: 11, color: Colors.grey),
            ),
          ],
        ],
      ),
    );
  }
}
