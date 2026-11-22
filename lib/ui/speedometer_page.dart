import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../gps/gps_speed_controller.dart';
import 'gauge_painter.dart';

class SpeedometerPage extends StatefulWidget {
  const SpeedometerPage({super.key});

  @override
  State<SpeedometerPage> createState() => _SpeedometerPageState();
}

class _SpeedometerPageState extends State<SpeedometerPage> {
  late final GpsSpeedController gps;

  @override
  void initState() {
    super.initState();
    gps = GpsSpeedController();
    gps.addListener(_onGps);
    WidgetsBinding.instance.addPostFrameCallback((_) => gps.start());
  }

  void _onGps() {
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    gps
      ..removeListener(_onGps)
      ..dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final speed = gps.speedInUnit;
    final digital = gps.hasFix ? speed.round().clamp(0, 999) : 0;

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      child: Scaffold(
        backgroundColor: const Color(0xFF07090F),
        body: SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(18, 8, 18, 16),
            child: Column(
              children: [
                _TopBar(gps: gps),
                const SizedBox(height: 8),
                Expanded(
                  child: LayoutBuilder(
                    builder: (context, constraints) {
                      final side = constraints.biggest.shortestSide.clamp(
                        280.0,
                        460.0,
                      );
                      return Center(
                        child: SizedBox(
                          width: side,
                          height: side,
                          child: Stack(
                            alignment: Alignment.center,
                            children: [
                              CustomPaint(
                                size: Size.square(side),
                                painter: GaugePainter(
                                  speed: speed,
                                  maxScale: gps.gaugeMax,
                                  maxMark: gps.maxSpeedInUnit,
                                ),
                              ),
                              Column(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  const SizedBox(height: 28),
                                  Text(
                                    gps.hasFix ? '$digital' : '--',
                                    style: const TextStyle(
                                      color: Colors.white,
                                      fontSize: 82,
                                      height: 0.9,
                                      fontWeight: FontWeight.w700,
                                      letterSpacing: -2,
                                    ),
                                  ),
                                  Text(
                                    gps.unitLabel.toUpperCase(),
                                    style: const TextStyle(
                                      color: Color(0xFF00E5FF),
                                      fontSize: 18,
                                      fontWeight: FontWeight.w700,
                                      letterSpacing: 4,
                                    ),
                                  ),
                                  const SizedBox(height: 6),
                                  Text(
                                    _statusLabel(gps),
                                    style: TextStyle(
                                      color: _statusColor(gps.status),
                                      fontSize: 13,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                      );
                    },
                  ),
                ),
                _StatsRow(gps: gps),
                const SizedBox(height: 14),
                _Details(gps: gps),
                const SizedBox(height: 16),
                _Actions(gps: gps),
                if (_needsPermissionAction(gps.status)) ...[
                  const SizedBox(height: 12),
                  _PermissionBanner(gps: gps),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _TopBar extends StatelessWidget {
  const _TopBar({required this.gps});

  final GpsSpeedController gps;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        const Icon(Icons.speed, color: Color(0xFF00E5FF), size: 22),
        const SizedBox(width: 8),
        const Text(
          'VELOCÍMETRO GPS',
          style: TextStyle(
            color: Colors.white,
            fontWeight: FontWeight.w800,
            letterSpacing: 1.4,
          ),
        ),
        const Spacer(),
        _SignalPips(quality: gps.satelliteFixQuality),
        const SizedBox(width: 8),
        Text(
          gps.accuracyMeters > 0
              ? '±${gps.accuracyMeters.toStringAsFixed(0)} m'
              : 'GPS',
          style: const TextStyle(color: Color(0xFF9AABC8), fontSize: 12),
        ),
      ],
    );
  }
}

class _SignalPips extends StatelessWidget {
  const _SignalPips({required this.quality});

  final int quality;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: List.generate(4, (index) {
        final on = index < quality;
        return Container(
          margin: const EdgeInsets.only(left: 3),
          width: 5,
          height: 8.0 + index * 3,
          decoration: BoxDecoration(
            color: on ? const Color(0xFF4DFFB5) : const Color(0xFF243044),
            borderRadius: BorderRadius.circular(2),
          ),
        );
      }),
    );
  }
}

class _StatsRow extends StatelessWidget {
  const _StatsRow({required this.gps});

  final GpsSpeedController gps;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        _StatCard(
          label: 'MÁXIMA',
          value: gps.maxSpeedInUnit.toStringAsFixed(0),
          unit: gps.unitLabel,
        ),
        const SizedBox(width: 10),
        _StatCard(
          label: 'PROMEDIO',
          value: gps.averageSpeedInUnit.toStringAsFixed(0),
          unit: gps.unitLabel,
        ),
        const SizedBox(width: 10),
        _StatCard(
          label: 'DISTANCIA',
          value: _formatDistance(gps.distanceMeters),
          unit: gps.distanceMeters >= 1000 ? 'km' : 'm',
        ),
      ],
    );
  }

  String _formatDistance(double meters) {
    if (meters >= 1000) return (meters / 1000).toStringAsFixed(2);
    return meters.toStringAsFixed(0);
  }
}

class _StatCard extends StatelessWidget {
  const _StatCard({
    required this.label,
    required this.value,
    required this.unit,
  });

  final String label;
  final String value;
  final String unit;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 10),
        decoration: BoxDecoration(
          color: const Color(0xFF101624),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: const Color(0xFF1E2A40)),
        ),
        child: Column(
          children: [
            Text(
              label,
              style: const TextStyle(
                color: Color(0xFF7E90B0),
                fontSize: 11,
                fontWeight: FontWeight.w700,
                letterSpacing: 0.8,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              value,
              style: const TextStyle(
                color: Colors.white,
                fontSize: 22,
                fontWeight: FontWeight.w800,
              ),
            ),
            Text(
              unit,
              style: const TextStyle(color: Color(0xFF00E5FF), fontSize: 11),
            ),
          ],
        ),
      ),
    );
  }
}

class _Details extends StatelessWidget {
  const _Details({required this.gps});

  final GpsSpeedController gps;

  @override
  Widget build(BuildContext context) {
    final coords = gps.latitude == null
        ? 'Sin coordenadas'
        : '${gps.latitude!.toStringAsFixed(5)}, ${gps.longitude!.toStringAsFixed(5)}';
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: const Color(0xFF101624),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFF1E2A40)),
      ),
      child: Row(
        children: [
          Expanded(
            child: _Mini(icon: Icons.explore, label: 'Rumbo', value: _heading()),
          ),
          Expanded(
            child: _Mini(
              icon: Icons.terrain,
              label: 'Altitud',
              value: '${gps.altitudeMeters.toStringAsFixed(0)} m',
            ),
          ),
          Expanded(
            flex: 2,
            child: _Mini(icon: Icons.my_location, label: 'Posición', value: coords),
          ),
        ],
      ),
    );
  }

  String _heading() {
    if (!gps.hasFix) return '--';
    const dirs = ['N', 'NE', 'E', 'SE', 'S', 'SO', 'O', 'NO'];
    final index = ((gps.headingDegrees + 22.5) % 360 / 45).floor();
    return '${gps.headingDegrees.toStringAsFixed(0)}° ${dirs[index]}';
  }
}

class _Mini extends StatelessWidget {
  const _Mini({required this.icon, required this.label, required this.value});

  final IconData icon;
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 6),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, size: 14, color: const Color(0xFF00E5FF)),
              const SizedBox(width: 4),
              Text(
                label,
                style: const TextStyle(color: Color(0xFF7E90B0), fontSize: 11),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            value,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 12,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }
}

class _Actions extends StatelessWidget {
  const _Actions({required this.gps});

  final GpsSpeedController gps;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: OutlinedButton(
            onPressed: gps.toggleUnit,
            style: _btnStyle(),
            child: Text(gps.useKmh ? 'Cambiar a mph' : 'Cambiar a km/h'),
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: FilledButton(
            onPressed: gps.resetTrip,
            style: FilledButton.styleFrom(
              backgroundColor: const Color(0xFF00E5FF),
              foregroundColor: const Color(0xFF041018),
              padding: const EdgeInsets.symmetric(vertical: 14),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(14),
              ),
            ),
            child: const Text('Reiniciar viaje'),
          ),
        ),
      ],
    );
  }

  ButtonStyle _btnStyle() {
    return OutlinedButton.styleFrom(
      foregroundColor: Colors.white,
      side: const BorderSide(color: Color(0xFF2A3B58)),
      padding: const EdgeInsets.symmetric(vertical: 14),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
    );
  }
}

class _PermissionBanner extends StatelessWidget {
  const _PermissionBanner({required this.gps});

  final GpsSpeedController gps;

  @override
  Widget build(BuildContext context) {
    final forever = gps.status == GpsStatus.deniedForever;
    final disabled = gps.status == GpsStatus.serviceDisabled;
    return SizedBox(
      width: double.infinity,
      child: FilledButton.tonal(
        onPressed: () async {
          if (disabled) {
            await gps.openLocationSettings();
          } else if (forever) {
            await gps.openAppSettings();
          } else {
            await gps.start();
          }
        },
        child: Text(
          disabled
              ? 'Activar ubicación del sistema'
              : forever
              ? 'Abrir ajustes y conceder GPS'
              : 'Conceder permiso de GPS',
        ),
      ),
    );
  }
}

String _statusLabel(GpsSpeedController gps) {
  switch (gps.status) {
    case GpsStatus.idle:
    case GpsStatus.requestingPermission:
      return 'Preparando GPS…';
    case GpsStatus.serviceDisabled:
      return 'Activa la ubicación del teléfono';
    case GpsStatus.denied:
    case GpsStatus.deniedForever:
      return 'Se necesita permiso de ubicación';
    case GpsStatus.searching:
      return 'Buscando satélites GPS…';
    case GpsStatus.tracking:
      return gps.accuracyMeters <= 12
          ? 'GPS físico en tiempo real'
          : 'Señal GPS débil, sal al exterior';
  }
}

Color _statusColor(GpsStatus status) {
  switch (status) {
    case GpsStatus.tracking:
      return const Color(0xFF4DFFB5);
    case GpsStatus.searching:
    case GpsStatus.requestingPermission:
      return const Color(0xFFFFC107);
    case GpsStatus.denied:
    case GpsStatus.deniedForever:
    case GpsStatus.serviceDisabled:
      return const Color(0xFFFF6B81);
    case GpsStatus.idle:
      return const Color(0xFF9AABC8);
  }
}

bool _needsPermissionAction(GpsStatus status) {
  return status == GpsStatus.denied ||
      status == GpsStatus.deniedForever ||
      status == GpsStatus.serviceDisabled;
}
