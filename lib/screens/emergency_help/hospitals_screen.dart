import 'package:flutter/material.dart';

import 'nearby_places_screen.dart';

class HospitalsScreen extends StatelessWidget {
  const HospitalsScreen({super.key});

  @override
  Widget build(BuildContext context) => const NearbyPlacesScreen(
        title: 'Nearby Hospitals',
        kinds: ['hospital'],
        isShelter: false,
      );
}
